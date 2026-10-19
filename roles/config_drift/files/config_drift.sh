#!/usr/bin/env bash

set -euo pipefail

SERVICE_NAME="${1:-}"
EXPECTED_IMAGE="${2:-}"
PORT="${3:-}"
DATA_DIRECTORY="${4:-}"

PASSED=0
DRIFTED=0

HEALTH_STATUS="UNKNOWN"

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"

LOG_DIR=""/home/ghost/devops-lab-logs""
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/config_drift_${SERVICE_NAME}_${TIMESTAMP}.log"

DEPENDENCIES=(
    docker
    tee
    date
)

# ============================================================
# VALIDATE INPUT
# ============================================================

if [[ -z "$SERVICE_NAME" || -z "$EXPECTED_IMAGE" || -z "$PORT" || -z "$DATA_DIRECTORY" ]]; then
    echo "[ERROR] Missing required arguments"
    echo "Usage: $0 <service> <expected_image> <port> <data_directory>"
    exit 2
fi

# ============================================================
# CHECK DEPENDENCIES
# ============================================================

for dependency in "${DEPENDENCIES[@]}"; do
    if command -v "$dependency" > /dev/null 2>&1; then
        echo "[PASS] $dependency exists"
        ((++PASSED))
    else
        echo "[ERROR] $dependency does not exist"
        exit 2
    fi
done

# ============================================================
# BASIC SETUP
# ============================================================

mkdir -p "$LOG_DIR"

exec > >(tee -a "$LOG_FILE") 2>&1

# ============================================================
# CHECK DOCKER
# ============================================================

if docker info > /dev/null 2>&1; then
    echo "[PASS] Docker is running"
    ((++PASSED))
else
    echo "[ERROR] Docker is not running"
    exit 2
fi

# ============================================================
# VALIDATE SERVICE
# ============================================================

case "$SERVICE_NAME" in
    redis|rabbitmq)
        echo "[PASS] Supported service: $SERVICE_NAME"
        ((++PASSED))
        ;;
    *)
        echo "[ERROR] Unsupported service: $SERVICE_NAME"
        exit 2
        ;;
esac

# ============================================================
# CHECK CONTAINER EXISTS
# ============================================================

if ! docker inspect "$SERVICE_NAME" > /dev/null 2>&1; then
    echo "[ERROR] Container does not exist: $SERVICE_NAME"
    exit 2
fi

echo "[PASS] $SERVICE_NAME container exists"
((++PASSED))

# ============================================================
# CHECK CONTAINER RUNNING
# ============================================================

RUNNING_STATE="$(
    docker inspect \
        --format='{{.State.Running}}' \
        "$SERVICE_NAME"
)"

if [[ "$RUNNING_STATE" == "true" ]]; then
    echo "[PASS] $SERVICE_NAME container is running"
    ((++PASSED))
else
    echo "[ERROR] $SERVICE_NAME container is not running"
    exit 2
fi

# ============================================================
# CHECK DOCKER IMAGE
# ============================================================

ACTUAL_IMAGE="$(
    docker inspect \
        --format='{{.Config.Image}}' \
        "$SERVICE_NAME"
)"

echo "Expected image: $EXPECTED_IMAGE"
echo "Actual image:   $ACTUAL_IMAGE"

if [[ "$ACTUAL_IMAGE" == "$EXPECTED_IMAGE" ]]; then
    echo "[PASS] Docker image matches expected configuration"
    ((++PASSED))
else
    echo "[DRIFT] Docker image does not match"
    ((++DRIFTED))
fi

# ============================================================
# CHECK DATA DIRECTORY
# ============================================================

if [[ -d "$DATA_DIRECTORY" ]]; then
    echo "[PASS] Data directory exists"
    ((++PASSED))
else
    echo "[DRIFT] Data directory is missing"
    ((++DRIFTED))
fi

# ============================================================
# CHECK PORT MATCH
# ============================================================

PORT_MAPPING="$(docker port "$SERVICE_NAME" "${PORT}/tcp" 2>/dev/null || true)"

ACTUAL_PORT="${PORT_MAPPING##*:}"

echo "Expected port: $PORT"
echo "Actual port:   $ACTUAL_PORT"

if [[ "$ACTUAL_PORT" == "$PORT" ]]; then
    echo "[PASS] Ports match"
    ((++PASSED))
else
    echo "[DRIFT] Ports didn't match"
    ((++DRIFTED))
fi

# ============================================================
# HEALTH CHECK
# ============================================================

case "$SERVICE_NAME" in
    redis)
        echo "Starting Redis health check"

        REDIS_HEALTH="$(
            docker exec "$SERVICE_NAME" redis-cli ping 2>/dev/null || true
        )"

        if [[ "$REDIS_HEALTH" == "PONG" ]]; then
            echo "[HEALTHY] Redis is healthy"
            HEALTH_STATUS="HEALTHY"
            ((++PASSED))
        else
            echo "[UNHEALTHY] Redis health check failed"
            HEALTH_STATUS="UNHEALTHY"
        fi
        ;;

    rabbitmq)
        echo "Starting RabbitMQ health check"

        if docker exec "$SERVICE_NAME" rabbitmq-diagnostics -q ping > /dev/null 2>&1; then
            echo "[HEALTHY] RabbitMQ is healthy"
            HEALTH_STATUS="HEALTHY"
            ((++PASSED))
        else
            echo "[UNHEALTHY] RabbitMQ health check failed"
            HEALTH_STATUS="UNHEALTHY"
        fi
        ;;
esac

# ============================================================
# SUMMARY
# ============================================================

echo
echo "========================================"
echo "CONFIGURATION DRIFT REPORT"
echo "========================================"
echo "Service:          $SERVICE_NAME"
echo "Expected image:   $EXPECTED_IMAGE"
echo "Actual image:     $ACTUAL_IMAGE"
echo "Expected port:    $PORT"
echo "Actual port:      $ACTUAL_PORT"
echo "Data directory:   $DATA_DIRECTORY"
echo "Passed:           $PASSED"
echo "Drifted:          $DRIFTED"
echo "Health:           $HEALTH_STATUS"

if [[ "$DRIFTED" -gt 0 ]]; then
    echo "Status:           DRIFT DETECTED"
    echo "========================================"
    exit 1

elif [[ "$HEALTH_STATUS" == "UNHEALTHY" ]]; then
    echo "Status:           NO DRIFT - SERVICE UNHEALTHY"
    echo "========================================"
    exit 1

else
    echo "Status:           NO DRIFT"
    echo "========================================"
    exit 0
fi