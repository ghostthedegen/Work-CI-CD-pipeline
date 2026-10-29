#!/usr/bin/env bash

set -euo pipefail

LOG_DIR="${1:-/home/ghost/devops-lab-logs}"
ERROR_THRESHOLD="${2:-5}"
LINE_CHECK="${3:-1000}"

FILES_CHECKED=0
FILES_PASSED=0
FILES_FAILED=0

RECOVERY_FAILURES=0

declare -A RECOVERY_ATTEMPTED=()

TOTAL_ERRORS=0
TOTAL_FAILS=0
TOTAL_UNHEALTHY=0
TOTAL_DRIFT=0
TOTAL_WARNINGS=0
TOTAL_LINES_CHECKED=0

FAILED_FILES=()
FAILED_MESSAGES=()

# ======================================
# VALIDATE ARGUMENTS
# ======================================

if [[ -z "$LOG_DIR" ]]; then
    echo "ERROR: Log directory was not provided"
    exit 2
fi

if [[ ! -d "$LOG_DIR" ]]; then
    echo "ERROR: Log directory does not exist: $LOG_DIR"
    exit 2
fi

DEPENDENCIES=(
    grep
    tail
    tee
    date
    wc
    awk
    sort
    head
    df
    du
)

for dependency in "${DEPENDENCIES[@]}"; do
    if ! command -v "$dependency" > /dev/null 2>&1; then
        echo "ERROR: $dependency is not installed"
        exit 2
    fi
done

if [[ ! "$LINE_CHECK" =~ ^[0-9]+$ ]]; then
    echo "ERROR: LINE_CHECK must contain digits only"
    exit 2
fi

if [[ "$LINE_CHECK" -eq 0 ]]; then
    echo "ERROR: LINE_CHECK must be larger than 0"
    exit 2
fi

if [[ ! "$ERROR_THRESHOLD" =~ ^[0-9]+$ ]]; then
    echo "ERROR: ERROR_THRESHOLD must contain digits only"
    exit 2
fi

if [[ "$ERROR_THRESHOLD" -eq 0 ]]; then
    echo "ERROR: ERROR_THRESHOLD must be larger than 0"
    exit 2
fi

# ======================================
# LOGGING
# ======================================

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

OUTPUT_DIR="/home/ghost/devops-lab-logs/analyzer"
LOG_OUTPUT="$OUTPUT_DIR/full_logs_${TIMESTAMP}.log"

mkdir -p "$OUTPUT_DIR"

exec > >(tee -a "$LOG_OUTPUT") 2>&1

# ======================================
# FIND LOG FILES
# ======================================

shopt -s nullglob

LOG_FILES=("$LOG_DIR"/*.log)

if [[ ${#LOG_FILES[@]} -eq 0 ]]; then
    echo "ERROR: No log files found in $LOG_DIR"
    exit 2
fi

# ======================================
# RUN TEST
# ======================================

START_TIME="$(date +%s)"
START_TIMESTAMP="$(date '+%Y-%m-%d %H:%M:%S')"

echo "======================================"
echo "DEVOPS LAB LOG ANALYZER"
echo "======================================"
echo "Started: $START_TIMESTAMP"
echo "Directory: $LOG_DIR"
echo "Line check: $LINE_CHECK"
echo "Error threshold: $ERROR_THRESHOLD"
echo "======================================"

for log_file in "${LOG_FILES[@]}"; do

    echo
    echo "======================================"
    echo "Checking: $log_file"
    echo "======================================"

    ((++FILES_CHECKED))

    if ! RECENT_LOG="$(tail -n "$LINE_CHECK" "$log_file")"; then
        echo "[FAIL] Unable to read $log_file"
        FAILED_FILES+=("$log_file")
        FAILED_MESSAGES+=("[FAIL] Unable to read log file")
        ((++FILES_FAILED))
        continue
    fi

    ERROR_COUNT="$(
        printf '%s\n' "$RECENT_LOG" |
        grep -Fic "[ERROR]" || true
    )"

    WARNING_COUNT="$(
        printf '%s\n' "$RECENT_LOG" |
        grep -Fic "[WARNING]" || true
    )"

    UNHEALTHY_COUNT="$(
        printf '%s\n' "$RECENT_LOG" |
        grep -Fic "[UNHEALTHY]" || true
    )"

    FAIL_COUNT="$(
        printf '%s\n' "$RECENT_LOG" |
        grep -Fic "[FAIL]" || true
    )"

    DRIFT_COUNT="$(
        printf '%s\n' "$RECENT_LOG" |
        grep -Fic "[DRIFT]" || true
    )"

    TOTAL_LINES="$(
        printf '%s\n' "$RECENT_LOG" |
        wc -l
    )"

    TOTAL_ERRORS=$((TOTAL_ERRORS + ERROR_COUNT))
    TOTAL_FAILS=$((TOTAL_FAILS + FAIL_COUNT))
    TOTAL_UNHEALTHY=$((TOTAL_UNHEALTHY + UNHEALTHY_COUNT))
    TOTAL_DRIFT=$((TOTAL_DRIFT + DRIFT_COUNT))
    TOTAL_WARNINGS=$((TOTAL_WARNINGS + WARNING_COUNT))
    TOTAL_LINES_CHECKED=$((TOTAL_LINES_CHECKED + TOTAL_LINES))

    echo "Lines checked: $TOTAL_LINES"
    echo "Errors:        $ERROR_COUNT"
    echo "Fails:         $FAIL_COUNT"
    echo "Unhealthy:     $UNHEALTHY_COUNT"
    echo "Drift:         $DRIFT_COUNT"
    echo "Warnings:      $WARNING_COUNT"

    if [[ "$ERROR_COUNT" -gt 0 ||
          "$FAIL_COUNT" -gt 0 ||
          "$UNHEALTHY_COUNT" -gt 0 ||
          "$DRIFT_COUNT" -gt 0 ]]; then

        echo
        echo "Recent problems:"

        printf '%s\n' "$RECENT_LOG" |
            grep -Fi \
                -e "[ERROR]" \
                -e "[FAIL]" \
                -e "[UNHEALTHY]" \
                -e "[DRIFT]" |
            tail -n 20 || true
    fi

    # ======================================
    # FILE STATUS
    # ======================================

    if [[ "$ERROR_COUNT" -ge "$ERROR_THRESHOLD" ||
            "$FAIL_COUNT" -gt 0 ||
            "$UNHEALTHY_COUNT" -gt 0 ||
            "$DRIFT_COUNT" -gt 0 ]]; then

        echo "[FAIL] Problems found in $log_file"

        FAILED_FILES+=("$log_file")

        PROBLEM_LINES="$(
            printf '%s\n' "$RECENT_LOG" |
            grep -Fi \
                -e "[ERROR]" \
                -e "[FAIL]" \
                -e "[UNHEALTHY]" \
                -e "[DRIFT]" |
            tail -n 20 || true
        )"
        

        FAILED_MESSAGES+=("$PROBLEM_LINES")

        ((++FILES_FAILED))

    elif [[ "$ERROR_COUNT" -gt 0 ]]; then

        echo "[WARNING] Errors found, but count is below the failure threshold"
        ((++FILES_PASSED))

    elif [[ "$WARNING_COUNT" -gt 0 ]]; then

        echo "[WARNING] Warnings found, but no critical problems"
        ((++FILES_PASSED))

    else

        echo "[PASS] Log is clean"
        ((++FILES_PASSED))
    fi

done

diagnose_problem() {
    local problem="$1"
    local confirm=""

    # Convert message to lowercase for easier matching
    problem="${problem,,}"

    # ============================================================
    # REDIS STOPPED
    # ============================================================

    if [[ "$problem" == *"redis"* &&
          ( "$problem" == *"not running"* ||
            "$problem" == *"stopped"* ||
            "$problem" == *"failed to start"* ) ]]; then

        echo "Diagnosis: Redis container/service is not running"
        echo "Recommended fix: Restart Redis and verify it returns PONG."

        if ! command -v docker >/dev/null 2>&1; then
            echo "[FAIL] Docker command is not available"
            ((++RECOVERY_FAILURES))
            return 0
        fi

        if [[ -n "${RECOVERY_ATTEMPTED[redis_restart]:-}" ]]; then
            echo "Recovery already attempted for Redis; skipping duplicate action."
            return 0
        fi

        if ! read -r -p "Run recommended fix? [y/N]: " confirm < /dev/tty 2>/dev/null; then
            echo "[WARNING] No interactive TTY available; recovery skipped"
            return 0
        fi

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
            echo "User approved recovery"
            RECOVERY_ATTEMPTED[redis_restart]=1

            if docker restart redis >/dev/null; then
                echo "Redis restart command completed"

                REDIS_HEALTH="$(
                    docker exec redis redis-cli PING 2>/dev/null || true
                )"

                if [[ "$REDIS_HEALTH" == "PONG" ]]; then
                    echo "[RECOVERED] Redis is healthy"
                else
                    echo "[FAIL] Redis is still unhealthy"
                    ((++RECOVERY_FAILURES))
                fi

            else
                echo "[FAIL] Failed to restart Redis"
                ((++RECOVERY_FAILURES))
            fi

        else
            echo "Recovery skipped by user"
        fi

    # ============================================================
    # REDIS HEALTH
    # ============================================================

    elif [[ "$problem" == *"redis"* &&
            ( "$problem" == *"ping"* ||
              "$problem" == *"pong"* ||
              "$problem" == *"health check"* ) ]]; then

        echo "Diagnosis: Redis is failing its health check"
        echo "Recommended fix: Restart Redis and rerun its health check."

        if ! command -v docker >/dev/null 2>&1; then
            echo "[FAIL] Docker command is not available"
            ((++RECOVERY_FAILURES))
            return 0
        fi

        if [[ -n "${RECOVERY_ATTEMPTED[redis_restart]:-}" ]]; then
            echo "Recovery already attempted for Redis; skipping duplicate action."
            return 0
        fi

        if ! read -r -p "Run recommended fix? [y/N]: " confirm < /dev/tty 2>/dev/null; then
            echo "[WARNING] No interactive TTY available; recovery skipped"
            return 0
        fi

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
            echo "User approved recovery"
            RECOVERY_ATTEMPTED[redis_restart]=1

            if docker restart redis >/dev/null; then

                REDIS_HEALTH="$(
                    docker exec redis redis-cli PING 2>/dev/null || true
                )"

                if [[ "$REDIS_HEALTH" == "PONG" ]]; then
                    echo "[RECOVERED] Redis is healthy"
                else
                    echo "[FAIL] Redis is still unhealthy"
                    ((++RECOVERY_FAILURES))
                fi

            else
                echo "[FAIL] Failed to restart Redis"
                ((++RECOVERY_FAILURES))
            fi

        else
            echo "Recovery skipped by user"
        fi

    # ============================================================
    # RABBITMQ
    # ============================================================

    elif [[ "$problem" == *"rabbitmq"* &&
            ( "$problem" == *"unhealthy"* ||
              "$problem" == *"ping"* ||
              "$problem" == *"health check"* ||
              "$problem" == *"not running"* ||
              "$problem" == *"stopped"* ||
              "$problem" == *"failed to start"* ) ]]; then

        echo "Diagnosis: RabbitMQ health problem"
        echo "Recommended fix: Restart RabbitMQ and retry its health check."

        if ! command -v docker >/dev/null 2>&1; then
            echo "[FAIL] Docker command is not available"
            ((++RECOVERY_FAILURES))
            return 0
        fi

        if [[ -n "${RECOVERY_ATTEMPTED[rabbitmq_restart]:-}" ]]; then
            echo "Recovery already attempted for RabbitMQ; skipping duplicate action."
            return 0
        fi

        if ! read -r -p "Run recommended fix? [y/N]: " confirm < /dev/tty 2>/dev/null; then
            echo "[WARNING] No interactive TTY available; recovery skipped"
            return 0
        fi

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
            echo "User approved recovery"
            RECOVERY_ATTEMPTED[rabbitmq_restart]=1

            if docker restart rabbitmq >/dev/null; then
                echo "RabbitMQ restart command completed"

                HEALTH_OK="false"

                for attempt in {1..10}; do
                    echo "RabbitMQ health check attempt $attempt/10"

                    if docker exec rabbitmq \
                        rabbitmq-diagnostics -q ping \
                        >/dev/null 2>&1; then

                        HEALTH_OK="true"
                        break
                    fi

                    sleep 3
                done

                if [[ "$HEALTH_OK" == "true" ]]; then
                    echo "[RECOVERED] RabbitMQ is healthy"
                else
                    echo "[FAIL] RabbitMQ is still unhealthy after 10 attempts"
                    ((++RECOVERY_FAILURES))
                fi

            else
                echo "[FAIL] Failed to restart RabbitMQ"
                ((++RECOVERY_FAILURES))
            fi

        else
            echo "Recovery skipped by user"
        fi

    # ============================================================
    # DOCKER IMAGE DRIFT
    # ============================================================

    elif [[ "$problem" == *"docker"* &&
            "$problem" == *"image"* &&
            "$problem" == *"match"* ]]; then

        echo "Diagnosis: Docker image configuration drift"
        echo "Recommended fix: Compare desired/running images and redeploy mismatched services."

        if ! command -v docker >/dev/null 2>&1; then
            echo "[FAIL] Docker command is not available"
            ((++RECOVERY_FAILURES))
            return 0
        fi

        if ! docker compose version >/dev/null 2>&1; then
            echo "[FAIL] Docker Compose is not available"
            ((++RECOVERY_FAILURES))
            return 0
        fi

        if [[ -n "${RECOVERY_ATTEMPTED[image_drift_scan]:-}" ]]; then
            echo "Docker image drift recovery already processed; skipping duplicate action."
            return 0
        fi

        if ! read -r -p "Run recommended fix? [y/N]: " confirm < /dev/tty 2>/dev/null; then
            echo "[WARNING] No interactive TTY available; recovery skipped"
            return 0
        fi

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
            echo "User approved recovery"
            RECOVERY_ATTEMPTED[image_drift_scan]=1

            # Deployed by the compose_stack role on the managed host
            COMPOSE_FILE="/opt/compose_stack/docker-compose.yml"

            CONTAINERS=(
                redis
                rabbitmq
            )

            if [[ ! -f "$COMPOSE_FILE" ]]; then
                echo "[FAIL] Compose file not found: $COMPOSE_FILE"
                ((++RECOVERY_FAILURES))
                return 0
            fi

            for container in "${CONTAINERS[@]}"; do

                case "$container" in
                    redis)
                        EXPECTED_IMAGE="redis/redis-stack-server:latest"
                        ;;

                    rabbitmq)
                        EXPECTED_IMAGE="rabbitmq:4-management"
                        ;;
                esac

                ACTUAL_IMAGE="$(
                    docker inspect \
                        --format='{{.Config.Image}}' \
                        "$container" 2>/dev/null || true
                )"

                echo "Container: $container"
                echo "Expected:  $EXPECTED_IMAGE"
                echo "Actual:    $ACTUAL_IMAGE"

                if [[ -z "$ACTUAL_IMAGE" ]]; then
                    echo "[FAIL] Unable to inspect $container"
                    ((++RECOVERY_FAILURES))
                    continue
                fi

                if [[ "$ACTUAL_IMAGE" == "$EXPECTED_IMAGE" ]]; then
                    echo "[PASS] $container image matches"
                    continue
                fi

                echo "[DRIFT] $container image does not match"

                if [[ -n "${RECOVERY_ATTEMPTED[image_$container]:-}" ]]; then
                    echo "Recovery already attempted for $container image drift"
                    continue
                fi

                RECOVERY_ATTEMPTED[image_$container]=1

                echo "Redeploying $container with the desired image"

                if docker compose -f "$COMPOSE_FILE" pull "$container" &&
                   docker compose -f "$COMPOSE_FILE" \
                       up -d --force-recreate "$container"; then

                    NEW_IMAGE="$(
                        docker inspect \
                            --format='{{.Config.Image}}' \
                            "$container" 2>/dev/null || true
                    )"

                    if [[ "$NEW_IMAGE" != "$EXPECTED_IMAGE" ]]; then
                        echo "[FAIL] $container still has the wrong image"
                        ((++RECOVERY_FAILURES))
                        continue
                    fi

                    echo "[RECOVERED] $container is now using $EXPECTED_IMAGE"

                    case "$container" in

                        redis)
                            REDIS_HEALTH="$(
                                docker exec redis \
                                    redis-cli PING \
                                    2>/dev/null || true
                            )"

                            if [[ "$REDIS_HEALTH" == "PONG" ]]; then
                                echo "[HEALTHY] Redis is healthy"
                            else
                                echo "[FAIL] Redis is unhealthy after redeploy"
                                ((++RECOVERY_FAILURES))
                            fi
                            ;;

                        rabbitmq)
                            RABBITMQ_HEALTH="false"

                            for attempt in {1..10}; do
                                echo "RabbitMQ health check attempt $attempt/10"

                                if docker exec rabbitmq \
                                    rabbitmq-diagnostics -q ping \
                                    >/dev/null 2>&1; then

                                    RABBITMQ_HEALTH="true"
                                    break
                                fi

                                sleep 3
                            done

                            if [[ "$RABBITMQ_HEALTH" == "true" ]]; then
                                echo "[HEALTHY] RabbitMQ is healthy"
                            else
                                echo "[FAIL] RabbitMQ is unhealthy after redeploy"
                                ((++RECOVERY_FAILURES))
                            fi
                            ;;
                    esac

                else
                    echo "[FAIL] Failed to redeploy $container"
                    ((++RECOVERY_FAILURES))
                fi

            done

        else
            echo "Recovery skipped by user"
        fi

    # ============================================================
    # SSH SERVICE RECOVERY
    # ============================================================

    elif [[ "$problem" == *"ssh"* &&
            ( "$problem" == *"not running"* ||
              "$problem" == *"stopped"* ||
              "$problem" == *"failed to start"* ||
              "$problem" == *"service failed"* ) ]]; then

        echo "Diagnosis: SSH service appears to be stopped or failed"
        echo "Recommended fix: Restart SSH on the current host and verify port 22."

        if [[ -n "${RECOVERY_ATTEMPTED[ssh_restart]:-}" ]]; then
            echo "Recovery already attempted for SSH; skipping duplicate action."
            return 0
        fi

        if ! read -r -p "Restart SSH on THIS host? [y/N]: " confirm < /dev/tty 2>/dev/null; then
            echo "[WARNING] No interactive TTY available; recovery skipped"
            return 0
        fi

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
            echo "User approved recovery"
            RECOVERY_ATTEMPTED[ssh_restart]=1

            if ! command -v systemctl >/dev/null 2>&1; then
                echo "[FAIL] systemctl is not available"
                ((++RECOVERY_FAILURES))
                return 0
            fi

            if sudo systemctl restart ssh; then

                if systemctl is-active --quiet ssh; then
                    echo "[RECOVERED] SSH service is active"

                    if command -v ss >/dev/null 2>&1; then
                        if ss -lnt | grep -Eq ':[[:space:]]*22[[:space:]]|:22[[:space:]]'; then
                            echo "[HEALTHY] SSH is listening on port 22"
                        else
                            echo "[FAIL] SSH is active but port 22 is not listening"
                            ((++RECOVERY_FAILURES))
                        fi
                    else
                        echo "[WARNING] ss is unavailable; service is active but port 22 was not verified"
                    fi

                else
                    echo "[FAIL] SSH service is still not active"
                    ((++RECOVERY_FAILURES))
                fi

            else
                echo "[FAIL] Failed to restart SSH"
                ((++RECOVERY_FAILURES))
            fi

        else
            echo "Recovery skipped by user"
        fi

    # ============================================================
    # SSH CONNECTIVITY / AUTHENTICATION
    # ============================================================

    elif [[ "$problem" == *"ssh"* &&
            ( "$problem" == *"connection"* ||
              "$problem" == *"unreachable"* ||
              "$problem" == *"authentication"* ||
              "$problem" == *"permission denied"* ||
              "$problem" == *"publickey"* ||
              "$problem" == *"timed out"* ) ]]; then

        echo "Diagnosis: SSH connectivity or authentication problem"
        echo "Recommended fix: Check reachability, firewall/routing, SSH user, keys, and permissions."
        echo "Automatic SSH restart skipped because this may be a remote network or authentication issue."

    # ============================================================
    # DISK
    # ============================================================

    elif [[ "$problem" == *"disk"* &&
            ( "$problem" == *"usage"* ||
              "$problem" == *"space"* ||
              "$problem" == *"threshold"* ) ]]; then

        echo "Diagnosis: Disk capacity problem"
        echo "Recommended fix: Inspect disk usage and the largest directories."

        FILE_CHECK="/"
        DISK_THRESHOLD=90

        DISK_USAGE="$(
            df -P "$FILE_CHECK" |
            awk 'NR==2 {gsub(/%/, "", $5); print $5}'
        )"

        AVAILABLE_SPACE="$(
            df -h "$FILE_CHECK" |
            awk 'NR==2 {print $4}'
        )"

        echo "Disk usage:      ${DISK_USAGE}%"
        echo "Available space: $AVAILABLE_SPACE"

        if [[ "$DISK_USAGE" -lt "$DISK_THRESHOLD" ]]; then
            echo "[PASS] Disk usage is within limits"

        else
            echo "[FAIL] Disk usage is above ${DISK_THRESHOLD}%"

            echo
            echo "Largest top-level directories:"

            LARGEST_DIRS="$(
                sudo du -x -h --max-depth=1 / 2>/dev/null |
                sort -hr |
                head -n 10
            )"

            printf '%s\n' "$LARGEST_DIRS"

            echo
            echo "Largest /var directories:"

            VAR_DIRS="$(
                sudo du -x -h --max-depth=1 /var 2>/dev/null |
                sort -hr |
                head -n 10
            )"

            printf '%s\n' "$VAR_DIRS"

            echo
            echo "Investigation recommendation:"

            if printf '%s\n' "$VAR_DIRS" | grep -q "/var/log"; then
                echo "- Check /var/log for large or old logs"
            fi

            if printf '%s\n' "$VAR_DIRS" | grep -q "/var/cache"; then
                echo "- Check /var/cache for unnecessary cached data"
            fi

            if printf '%s\n' "$VAR_DIRS" | grep -q "/var/lib"; then
                echo "- Check /var/lib for Docker, database, or application data"
            fi

            if printf '%s\n' "$LARGEST_DIRS" | grep -q "/opt"; then
                echo "- Check /opt for application data, deployments, or backups"
            fi

            if printf '%s\n' "$LARGEST_DIRS" | grep -q "/home"; then
                echo "- Check /home for large user files"
            fi

            echo
            echo "Automatic deletion disabled."
            echo "Manual approval required before cleanup."
        fi

    # ============================================================
    # UNKNOWN
    # ============================================================

    else
        echo "Diagnosis: UNKNOWN"
        echo "Recommended fix: Manual investigation required; no automatic action"
    fi
}



# ======================================
# FAILED LOG DIAGNOSIS / RECOVERY
# ======================================

echo
echo "======================================"
echo "FAILED LOGS"
echo "======================================"

if [[ ${#FAILED_FILES[@]} -eq 0 ]]; then
    echo "No failed logs to diagnose"
else
    for i in "${!FAILED_FILES[@]}"; do

        echo
        echo "======================================"
        echo "File: ${FAILED_FILES[$i]}"
        echo "======================================"

        while IFS= read -r problem; do

            [[ -z "$problem" ]] && continue

            echo "Problem:"
            echo "$problem"

            diagnose_problem "$problem"

            echo

        done <<< "${FAILED_MESSAGES[$i]}"

    done
fi

# ======================================
# FINAL SUMMARY
# ======================================

END_TIME="$(date +%s)"
TOTAL_TIME=$((END_TIME - START_TIME))

echo
echo "======================================"
echo "LOG ANALYSIS SUMMARY"
echo "======================================"
echo "Files checked:       $FILES_CHECKED"
echo "Files passed:        $FILES_PASSED"
echo "Files failed:        $FILES_FAILED"
echo "Lines checked:       $TOTAL_LINES_CHECKED"
echo "Errors:              $TOTAL_ERRORS"
echo "Fails:               $TOTAL_FAILS"
echo "Unhealthy:           $TOTAL_UNHEALTHY"
echo "Drift:               $TOTAL_DRIFT"
echo "Warnings:            $TOTAL_WARNINGS"
echo "Recovery failures:   $RECOVERY_FAILURES"
echo "Total runtime:        ${TOTAL_TIME}s"
echo "Analyzer log:        $LOG_OUTPUT"
echo "======================================"

# ======================================
# EXIT STATUS
# ======================================

if [[ "$RECOVERY_FAILURES" -gt 0 ]]; then
    echo "[FAIL] One or more recovery attempts failed"
    exit 1
elif [[ "$FILES_FAILED" -gt 0 ]]; then
    echo "[FAIL] Log analysis detected problems"
    exit 1
else
    echo "[PASS] All analyzed logs passed"
    exit 0
fi
