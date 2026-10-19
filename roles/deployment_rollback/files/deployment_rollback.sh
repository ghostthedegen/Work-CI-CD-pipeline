#!/usr/bin/env bash

set -euo pipefail

SERVICE="${1:-}"
BACKUP_FILE="${2:-}"

RESTORE_DIR="/tmp/rollback-$SERVICE"
DATA_DIR="/opt/$SERVICE/data"
RESTORE_SOURCE="$RESTORE_DIR/$(basename "$DATA_DIR")"

WAS_RUNNING="false"
HEALTH_OK="false"
SAFETY_RECOVERY_USED="false"

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"
SAFETY_BACKUP="/tmp/${SERVICE}-pre-rollback-${TIMESTAMP}.tar.gz"

START_TIME=$(date +%s)

LOG_DIR="/home/ghost/devops-lab-logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/deployment_rollback_${SERVICE}_${TIMESTAMP}.log"

# ============================================================
# BASIC SETUP
# ============================================================

exec > >(tee -a "$LOG_FILE") 2>&1


# ==========================================
# Root check
# ==========================================

if [[ $EUID -ne 0 ]]; then
    echo "This script must be run as root (or via sudo)."
    exit 2
fi


# ==========================================
# Validate service
# ==========================================

if [[ -z "$SERVICE" ]]; then
    echo "Service is missing"
    exit 2
else
    echo "Starting rollback for: $SERVICE"
fi


case "$SERVICE" in
    redis|rabbitmq)
        if [[ "$(docker inspect -f '{{.State.Running}}' "$SERVICE" 2>/dev/null)" == "true" ]]; then
            echo "$SERVICE is up and running"
            WAS_RUNNING="true"
        else
            echo "$SERVICE is not up and running"
            WAS_RUNNING="false"
        fi
        ;;

    *)
        echo "Error: Invalid service '$SERVICE'" >&2
        exit 2
        ;;
esac


# ==========================================
# Validate rollback backup
# ==========================================

if [[ -z "$BACKUP_FILE" ]]; then
    echo "Backup file was not entered"
    exit 2

elif [[ ! -f "$BACKUP_FILE" ]]; then
    echo "Backup file doesn't exist: $BACKUP_FILE"
    exit 2

else
    echo "Backup file exists: $BACKUP_FILE"
fi


# ==========================================
# Verify rollback archive
# ==========================================

if tar -tzf "$BACKUP_FILE" >/dev/null 2>&1; then
    echo "Backup archive is valid"
else
    echo "Backup archive is invalid"
    exit 2
fi


# ==========================================
# Prepare restore directory
# ==========================================

if [[ -d "$RESTORE_DIR" ]]; then
    echo "Removing old rollback directory"
    rm -rf -- "$RESTORE_DIR"
fi

if mkdir -p "$RESTORE_DIR"; then
    echo "Restore directory created: $RESTORE_DIR"
else
    echo "Failed to create restore directory"
    exit 2
fi


# ==========================================
# Extract rollback backup
# ==========================================

if tar -xzf "$BACKUP_FILE" -C "$RESTORE_DIR"; then
    echo "Extraction succeeded"
else
    echo "Failed to extract backup"
    exit 2
fi


# ==========================================
# Verify extracted files
# ==========================================

if [[ -z "$(ls -A "$RESTORE_DIR")" ]]; then
    echo "Restore directory is empty"
    exit 2
else
    echo "Restore directory contains files"
fi


# ==========================================
# Verify restore source
# ==========================================

if [[ -d "$RESTORE_SOURCE" ]]; then
    echo "Restore source found: $RESTORE_SOURCE"
else
    echo "Restore source does not exist: $RESTORE_SOURCE"
    exit 2
fi


# ==========================================
# Verify live data directory
# ==========================================

if [[ -d "$DATA_DIR" ]]; then
    echo "Live data directory found: $DATA_DIR"
else
    echo "Live data directory does not exist: $DATA_DIR"
    exit 2
fi


# ==========================================
# Stop container
# ==========================================

if [[ "$WAS_RUNNING" == "true" ]]; then
    echo "Stopping $SERVICE container"

    if docker stop "$SERVICE" >/dev/null 2>&1; then
        echo "$SERVICE stop command completed"
    else
        echo "Failed to stop $SERVICE"
        exit 2
    fi

    if [[ "$(docker inspect -f '{{.State.Running}}' "$SERVICE" 2>/dev/null)" == "false" ]]; then
        echo "$SERVICE successfully stopped"
    else
        echo "$SERVICE is still running"
        exit 2
    fi

else
    echo "$SERVICE was already stopped"
fi


# ==========================================
# Create safety backup of current live data
# ==========================================

if tar -czf "$SAFETY_BACKUP" \
    -C "$(dirname "$DATA_DIR")" \
    "$(basename "$DATA_DIR")"; then

    echo "Safety backup created: $SAFETY_BACKUP"

else
    echo "Safety backup failed"
    exit 2
fi


# ==========================================
# Verify safety backup exists
# ==========================================

if [[ -f "$SAFETY_BACKUP" ]]; then
    echo "Safety backup file exists: $SAFETY_BACKUP"
else
    echo "Safety backup file was not created"
    exit 2
fi


# ==========================================
# Verify safety backup archive
# ==========================================

if tar -tzf "$SAFETY_BACKUP" >/dev/null 2>&1; then
    echo "Safety backup verified"
else
    echo "Safety backup is invalid"
    exit 2
fi


# ==========================================
# Clear current live data
# ==========================================

if find "$DATA_DIR" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +; then
    echo "Current live data cleared"
else
    echo "Failed to clear current live data"
    exit 2
fi

if [[ -z "$(ls -A "$DATA_DIR")" ]]; then
    echo "Live data directory is empty"
else
    echo "Live data directory still contains files"
    exit 2
fi


# ==========================================
# Restore backup data
# ==========================================

if cp -a "$RESTORE_SOURCE"/. "$DATA_DIR"/; then
    echo "Backup data copied to $DATA_DIR"
else
    echo "Failed to restore backup data to $DATA_DIR"
    exit 2
fi

if [[ -n "$(ls -A "$DATA_DIR")" ]]; then
    echo "Backup data restored successfully"
else
    echo "Restore failed: $DATA_DIR is empty"
    exit 2
fi


# ==========================================
# Restore original container state
# ==========================================

if [[ "$WAS_RUNNING" == "true" ]]; then
    echo "Starting $SERVICE again"

    if docker start "$SERVICE" >/dev/null 2>&1; then
        echo "$SERVICE start command completed"
    else
        echo "Failed to start $SERVICE"
        exit 2
    fi

    if [[ "$(docker inspect -f '{{.State.Running}}' "$SERVICE" 2>/dev/null)" == "true" ]]; then
        echo "$SERVICE successfully started"
    else
        echo "$SERVICE is not running"
        exit 2
    fi

else
    echo "$SERVICE was originally stopped and will remain stopped"
fi


# ==========================================
# Health check service
# ==========================================

if [[ "$WAS_RUNNING" == "true" ]]; then

    case "$SERVICE" in

        redis)
            HEALTH_OK="false"

            for attempt in {1..10}; do

                if REDIS_HEALTH="$(docker exec redis redis-cli ping 2>/dev/null)"; then

                    if [[ "$REDIS_HEALTH" == "PONG" ]]; then
                        echo "Redis health check passed"
                        HEALTH_OK="true"
                        break
                    fi

                fi

                echo "Waiting for Redis to become healthy... $attempt/10"
                sleep 2

            done

            if [[ "$HEALTH_OK" != "true" ]]; then
                echo "Redis health check failed"
            fi
            ;;

        rabbitmq)
            HEALTH_OK="false"

            for attempt in {1..10}; do
                echo "Starting RabbitMQ health check attempt $attempt/10"

                if docker exec rabbitmq rabbitmq-diagnostics -q ping >/dev/null 2>&1; then
                    echo "RabbitMQ health check passed"
                    HEALTH_OK="true"
                    break
                fi

                echo "RabbitMQ is not ready yet"
                sleep 3
            done

            if [[ "$HEALTH_OK" == "false" ]]; then
                echo "RabbitMQ health check failed after 10 attempts"
            fi
            ;;

    esac

else
    echo "Health check skipped because $SERVICE was originally stopped"
    HEALTH_OK="true"
fi

# ==========================================
# Stop unhealthy container
# ==========================================

if [[ "$HEALTH_OK" == "false" ]]; then
    echo "Rollback health check failed - starting safety recovery"

    SAFETY_RECOVERY_USED="true"

    if docker stop "$SERVICE" >/dev/null 2>&1; then
        echo "$SERVICE stopped for safety recovery"

    else
        echo "Failed to stop $SERVICE for safety recovery"
        exit 1
    fi

    if [[ "$(docker inspect -f '{{.State.Running}}' "$SERVICE" 2>/dev/null)" == "false" ]]; then
        echo "$SERVICE confirmed stopped"

        if find "$DATA_DIR" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +; then
            echo "Failed rollback data cleared from $DATA_DIR"

            if [[ -z "$(ls -A "$DATA_DIR")" ]]; then
                echo "Failed rollback data cleared"

                if tar -xzf "$SAFETY_BACKUP" -C "$(dirname "$DATA_DIR")"; then
                    echo "Safety backup restore"

                        if [[ -n "$(ls -A "$DATA_DIR")" ]]; then
                            echo "Pre-rollback data restored successfully"

                                if docker start "$SERVICE" > /dev/null 2>&1; then
                                    echo " Service has started"

                                else 
                                    echo "Service has failed to start"
                                    exit 1
                                fi

                                if [[ "$(docker inspect -f '{{.State.Running}}' "$SERVICE" 2>/dev/null)" == "true" ]]; then
                                    echo "$SERVICE is running after safety recovery"

                                        case "$SERVICE" in
                                            redis)
                                                if REDIS_HEALTH="$(docker exec redis redis-cli ping 2>/dev/null)"; then

                                                    if [[ "$REDIS_HEALTH" == PONG ]]; then
                                                        echo "Redis is healthy"
                                                        HEALTH_OK="true"

                                                    else
                                                        echo "Redis is unhealthy"
                                                        exit 1
                                                    fi

                                               else
                                                    echo "Redis is unhealthy"
                                                    exit 1
                                                fi
                                                ;;
                                            
                                            rabbitmq)
                                                HEALTH_OK="false"

                                                for attempt in {1..10}; do
                                                    echo "Starting RabbitMQ safety recovery health check attempt $attempt/10"

                                                    if docker exec rabbitmq rabbitmq-diagnostics -q ping >/dev/null 2>&1; then
                                                        echo "RabbitMQ is healthy after safety recovery"
                                                        HEALTH_OK="true"
                                                        break
                                                    fi

                                                    echo "RabbitMQ is not ready yet after safety recovery"
                                                    sleep 3
                                                done

                                                if [[ "$HEALTH_OK" == "false" ]]; then
                                                    echo "RabbitMQ is unhealthy after safety recovery"
                                                    exit 1
                                                fi
                                                ;;
                                        esac
                                            
                                else
                                    echo "$SERVICE failed to start after safety recovery"
                                    exit 1
                                fi
                        
                        else
                            echo "Safety backup restore failed"
                            exit 1
                        fi

                else
                    echo "Safety backup restore failed"
                    exit 1
                fi

            else
                echo "Failed rollback data still exists"
                exit 1
            fi

        else
            echo "Failed to delete data in $DATA_DIR"
            exit 1
        fi

    else
        echo "$SERVICE failed to stop"
        exit 1
    fi

else
    echo "Health check passed - no safety recovery needed"
fi

# ==========================================
# Clean temporary restore directory
# ==========================================

if [[ -d "$RESTORE_DIR" ]]; then
    echo "Cleaning temporary restore directory: $RESTORE_DIR"

    if rm -rf -- "$RESTORE_DIR"; then
        echo "Restore directory cleaned up"
    else
        echo "Failed to clean restore directory"
        exit 2
    fi

else
    echo "No restore directory to clean"
fi


# ==========================================
# Final rollback report
# ==========================================

END_TIME=$(date +%s)
TOTAL_TIME=$((END_TIME - START_TIME))

echo
echo "================================================"
echo "ROLLBACK SUMMARY"
echo "================================================"
echo "Service:                     $SERVICE"
echo "Rollback backup:             $BACKUP_FILE"
echo "Live data directory:         $DATA_DIR"
echo "Was running before rollback: $WAS_RUNNING"
echo "Safety backup:               $SAFETY_BACKUP"
echo "Temporary restore directory: $RESTORE_DIR"
echo "Duration:                    ${TOTAL_TIME}s"
echo "Safety recovery used:        $SAFETY_RECOVERY_USED"
echo "================================================"

if [[ "$SAFETY_RECOVERY_USED" == "true" ]]; then
    echo "Rollback failed, but safety recovery succeeded"
    exit 1
else
    echo "Rollback completed successfully"
    exit 0
fi