#!/usr/bin/env bash

set -euo pipefail

SERVICE="${1:-}"

PASSED=0
FAILED=0
RECOVERED=0

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"

LOG_DIR="/home/ghost/devops-lab-logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/service_recovery_${SERVICE}_${TIMESTAMP}.log"

# ============================================================
# VALIDATION
# ============================================================

if [[ -z "$SERVICE" ]]; then
    echo "No service was provided"
    exit 2
fi

if ! command -v tee > /dev/null 2>&1; then
    echo "tee is not installed"
    exit 2
fi

# ============================================================
# LOGGING
# ============================================================

exec > >(tee -a "$LOG_FILE") 2>&1

echo "================================="
echo "SERVICE RECOVERY STARTED"
echo "Service: $SERVICE"
echo "================================="

# ============================================================
# SERVICE RECOVERY
# ============================================================

case "$SERVICE" in

    docker)
        if ! command -v systemctl > /dev/null 2>&1; then
            echo "[ERROR] systemctl is not installed"
            exit 2
        fi

        if systemctl is-active --quiet "$SERVICE"; then
            echo "[PASS] $SERVICE is running"
            ((++PASSED))

        else
            echo "[FAIL] $SERVICE is not running: restarting"

            if systemctl restart "$SERVICE"; then
                echo "$SERVICE restart command completed"

                if systemctl is-active --quiet "$SERVICE"; then
                    echo "[RECOVERED] $SERVICE is running"
                    ((++RECOVERED))
                else
                    echo "[FAIL] $SERVICE is still not running"
                    ((++FAILED))
                fi

            else
                echo "[FAIL] $SERVICE failed to restart"
                ((++FAILED))
            fi
        fi
        ;;

    redis|rabbitmq|nginx|uptime_kuma)
        if ! command -v docker > /dev/null 2>&1; then
            echo "[ERROR] Docker CLI is not installed"
            exit 2
        fi

        # Container names differ from service names for some services
        case "$SERVICE" in
            nginx)       CONTAINER="lab-nginx" ;;
            uptime_kuma) CONTAINER="uptime-kuma" ;;
            *)           CONTAINER="$SERVICE" ;;
        esac

        if [[ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || true)" == "true" ]]; then
            echo "[PASS] $CONTAINER container is running"
            ((++PASSED))

        else
            echo "[FAIL] $CONTAINER container is not running: restarting"

            if docker restart "$CONTAINER" > /dev/null 2>&1; then
                echo "$SERVICE restart command completed"

                if [[ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null || true)" == "true" ]]; then
                    echo "[RECOVERED] $CONTAINER container is running"
                    ((++RECOVERED))
                else
                    echo "[FAIL] $CONTAINER container is still not running"
                    ((++FAILED))
                fi

            else
                echo "[FAIL] $CONTAINER container failed to restart"
                ((++FAILED))
            fi
        fi
        ;;

    *)
        echo "[ERROR] Unsupported service: $SERVICE"
        exit 2
        ;;
esac

# ============================================================
# SUMMARY
# ============================================================

echo "========================="
echo "SERVICE RECOVERY SUMMARY"
echo "========================="
echo "Service:   $SERVICE"
echo "Passed:    $PASSED"
echo "Failed:    $FAILED"
echo "Recovered: $RECOVERED"
echo "========================="

# ============================================================
# EXIT CODE
# ============================================================

if [[ "$FAILED" -gt 0 ]]; then
    echo "[FAIL] Recovery failed"
    exit 1
else
    echo "[PASS] No recovery failures"
    exit 0
fi