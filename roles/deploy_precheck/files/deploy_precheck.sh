#!/usr/bin/env bash

set -euo pipefail

TARGET_HOST="${1:-}"
DISK_SPACE="${2:-20}"
MIN_MEMORY_MB="${3:-512}"

PASSED=0
FAILED=0

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"
START_TIME=$(date +%s)

LOG_DIR=""/home/ghost/devops-lab-logs""
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/deploy_precheck_${TIMESTAMP}.log"

exec > >(tee -a "$LOG_FILE") 2>&1

if [[ -z "$TARGET_HOST" ]]; then
    echo "The variable is empty"
    exit 1
fi 

if [[ ! "$DISK_SPACE" =~ ^[0-9]+$ ]]; then
    echo "disk space percentage must only contain digits"
    exit 1
fi

if [[ ! "$MIN_MEMORY_MB" =~ ^[0-9]+$ ]]; then
    echo "MIN MEMORY MB must only contain digits"
    exit 1
fi

echo "==========================="
echo "Start Time: "$TIMESTAMP""
echo "==========================="


DEPENDENCIES=(
    ping
    ssh
    awk
)

for dependency in "${DEPENDENCIES[@]}"; do
    if ! command -v "$dependency" > /dev/null 2>&1; then
        echo "$dependency is not installed"
        exit 1
    fi
done

SSH_CMD=(
    ssh
    -o ConnectTimeout=5 
    -o BatchMode=yes
)

if ping -c 2 "$TARGET_HOST" > /dev/null 2>&1; then
    echo "[PASS] $TARGET_HOST is reachable"
    ((++PASSED))
else
    echo "[FAIL] $TARGET_HOST is unreachable"
    ((++FAILED))
fi


if "${SSH_CMD[@]}" "$TARGET_HOST" true; then
    echo "[PASS] SSH connection successful"
    ((++PASSED))
else
    echo "[FAIL] SSH connection failed"
    ((++FAILED))
fi

if CHECK_MEM=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" free -m |
     awk '/Mem:/ {print $7}'
); then

    if [[ "$CHECK_MEM" -ge "$MIN_MEMORY_MB" ]]; then
        echo "[PASS] Available memory: ${CHECK_MEM} MB"
        ((++PASSED))
    else
        echo "[FAIL] Available memory is only ${CHECK_MEM} MB"
        ((++FAILED))
    fi
else
    echo "[FAIL] Unable to retrieve available memory"
    ((++FAILED))
fi

if USED_SPACE=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" "df -h /" |
     awk 'NR==2 {gsub(/%/, "", $5); print $5}'
); then

    FREE_SPACE=$((100 - USED_SPACE))

    if [[ "$FREE_SPACE" -ge "$DISK_SPACE" ]]; then
        echo "[PASS] Free disk space is ${FREE_SPACE}%"
        ((++PASSED))
    else 
        echo "[FAIL] Free disk space is only ${FREE_SPACE}%"
        ((++FAILED))
    fi

else
    echo "[FAIL] Unable to check disk space"
    ((++FAILED))
fi

END_TIME=$(date +%s)
TOTAL_DURATION=$((END_TIME - START_TIME))

echo "==========================="
echo "DEPLOYMENT PRECHECK SUMMARY"
echo "==========================="
echo "Passed: $PASSED"
echo "Failed: $FAILED"
echo "Duration: ${TOTAL_DURATION}s"
echo "Log file: $LOG_FILE"
echo "==========================="

if [[ "$FAILED" -gt 0 ]]; then
    echo "There's an error"
    exit 1
else
    echo "No errors"
    exit 0
fi

