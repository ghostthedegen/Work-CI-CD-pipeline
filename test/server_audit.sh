#!/usr/bin/env bash

set -euo pipefail

TARGET_HOST="${1:-}"
SSH_TIMEOUT="${2:-5}"
WARNING_THRESHOLD="${3:-80}"
CRITICAL_THRESHOLD="${4:-90}"
TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"


PASSED=0
FAILED=0
WARNINGS=0

echo "================================="
echo "DEVOPS LAB HEALTH CHECK"
echo "================================="
echo "Started: $(date)"
echo

START_TIME=$(date +%s)

if [[ ! "${WARNING_THRESHOLD}" =~ ^[0-9]+$ ]]; then
    echo "Must only contain digit"
    exit 1
fi

if [[ ! "${CRITICAL_THRESHOLD}" =~ ^[0-9]+$ ]]; then
    echo "Must only contain digit"
    exit 1
fi

if [[ "${WARNING_THRESHOLD}" -lt "${CRITICAL_THRESHOLD}" ]]; then
    echo "It is within the threshold"
else
    echo " It is not with the threshold"
    exit 1
fi

if [[ -z "$TARGET_HOST" ]]; then
    echo "Target host was not supplied"
    exit 1
fi

if [[ ! "$SSH_TIMEOUT" =~ ^[0-9]+$ ]]; then
    echo "This must only contain digits"
    exit 1
fi

if ! command -v ssh > /dev/null 2>&1; then
    echo "ssh is not installed"
    exit 1
fi

if ! command -v ping > /dev/null 2>&1; then
    echo "ping is not installed"
    exit 1
fi

if ! command -v awk > /dev/null 2>&1; then
    echo "awk is not installed"
    exit 1
fi

if ! command -v df > /dev/null 2>&1; then
    echo "df is not installed"
    exit 1
fi

if ! command -v grep > /dev/null 2>&1; then
    echo "grep is not installed"
    exit 1
fi

if ping -c 2 "$TARGET_HOST" > /dev/null 2>&1; then
    echo "[PASS] $TARGET_HOST is reachable"
    ((++PASSED))
else
    echo "[FAIL] $TARGET_HOST is unreachable"
    ((++FAILED))
fi

SSH_CMD=(
  ssh
  -o BatchMode=yes
  -o ConnectTimeout="$SSH_TIMEOUT"
)

if "${SSH_CMD[@]}" "$TARGET_HOST" true; then
    echo "[PASS] SSH connection successful"
    ((++PASSED))
else
    echo "[FAIL] SSH connection failed"
    ((++FAILED))
fi

if "${SSH_CMD[@]}" "$TARGET_HOST" "command -v docker" > /dev/null 2>&1; then
    echo "[PASS] Docker is installed"
    ((++PASSED))
else
    echo "[FAIL] Docker is not installed"
    ((++FAILED))
fi

if "${SSH_CMD[@]}" "$TARGET_HOST" "systemctl is-active --quiet docker" > /dev/null 2>&1; then
    echo "[PASS] Docker is running"
    ((++PASSED))
else
    echo "[FAIL] Docker is not running"
    ((++FAILED))
fi

DISK_USAGE=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" "df -h /" |
    awk 'NR==2 {gsub(/%/, "", $5); print $5}'
)

if [[ "$DISK_USAGE" -ge "$CRITICAL_THRESHOLD" ]]; then
    echo "[FAIL] Disk usage is ${DISK_USAGE}%"
    ((++FAILED))

elif [[ "$DISK_USAGE" -ge "$WARNING_THRESHOLD" ]]; then
    echo "[WARNING] Disk usage is ${DISK_USAGE}%"
    ((++WARNINGS))

else
    echo "[PASS] Disk usage is ${DISK_USAGE}%"
    ((++PASSED))
fi

MEMORY_USAGE=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" "free -b " |
    awk '/Mem:/ {print int($3/$2 * 100)}'
)

if [[ "$MEMORY_USAGE" -ge "$CRITICAL_THRESHOLD" ]]; then
    echo "[FAIL] Memory usage is ${MEMORY_USAGE}%"
    ((++FAILED))

elif [[ "$MEMORY_USAGE" -ge "$WARNING_THRESHOLD" ]]; then
    echo "[WARNING] Memory usage is ${MEMORY_USAGE}%"
    ((++WARNINGS))

else
    echo "[PASS] Memory usage is ${MEMORY_USAGE}%"
    ((++PASSED))
fi

FAILED_SERVICES=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" \
    "systemctl list-units --state=failed --no-legend --no-pager | wc -l"
)

if [[ "$FAILED_SERVICES" -eq 0 ]]; then
    echo "[PASS]No failed services"
    ((++PASSED))
else
    echo "[FAIL] $FAILED_SERVICES service(s) failed"

    "${SSH_CMD[@]}" "$TARGET_HOST" \
    "systemctl list-units --state=failed --no-legend --no-pager | awk '{print \$1}'"

    ((++FAILED))
fi

if ALL_CONTAINERS=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" "docker ps -a -q"
); then

    if RUNNING_CONTAINERS=$(
        "${SSH_CMD[@]}" "$TARGET_HOST" "docker ps -q"
    ); then

        TOTAL_CONTAINER=$(awk 'NF {count++} END {print count+0}' <<< "$ALL_CONTAINERS")
        RUNNING_CONTAINER=$(awk 'NF {count++} END {print count+0}' <<< "$RUNNING_CONTAINERS")

        if [[ "$TOTAL_CONTAINER" -eq 0 ]]; then
            echo "[FAIL] No Docker containers found"
            ((++FAILED))

        elif [[ "$TOTAL_CONTAINER" -eq "$RUNNING_CONTAINER" ]]; then
            echo "[PASS] All $TOTAL_CONTAINER Docker containers are running"
            ((++PASSED))

        else
            echo "[WARNING] $RUNNING_CONTAINER/$TOTAL_CONTAINER Docker containers are running"
            ((++WARNINGS))
        fi

    else
        echo "[FAIL] Unable to get running Docker containers"
        ((++FAILED))
    fi

else
    echo "[FAIL] Unable to get Docker containers"
    ((++FAILED))
fi

if CPU_USAGE=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" \
    "LC_ALL=C top -bn1 | awk '/%Cpu/ {print int(100 - \$8)}'"
); then
    echo "CPU usage: ${CPU_USAGE}%"

    if [[ "$CPU_USAGE" -ge "$CRITICAL_THRESHOLD" ]]; then
        echo "[FAIL] CPU usage is critical: ${CPU_USAGE}%/${CRITICAL_THRESHOLD}%"
        ((++FAILED))

    elif [[ "$CPU_USAGE" -ge "$WARNING_THRESHOLD" ]]; then
        echo "[WARNING] CPU usage is near the threshold: ${CPU_USAGE}%/${WARNING_THRESHOLD}%"
        ((++WARNINGS))

    else
        echo "[PASS] CPU usage is within limit: ${CPU_USAGE}%/${WARNING_THRESHOLD}%"
        ((++PASSED))
    fi

else
    echo "[FAIL] Getting CPU usage failed"
    ((++FAILED))
fi

if ERROR_LOG=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" \
    "grep -i 'error' /var/log/syslog || true"
); then

    ERROR_COUNT=$(printf '%s\n' "$ERROR_LOG" | awk 'NF {count++} END {print count+0}')

    if [[ "$ERROR_COUNT" -eq 0 ]]; then
        echo "[PASS] No errors found"
        ((++PASSED))

    elif [[ "$ERROR_COUNT" -le 4 ]]; then
        echo "[WARNING] $ERROR_COUNT error(s) found"
        printf '%s\n' "$ERROR_LOG" | tail -n 5
        ((++WARNINGS))

    else
        echo "[FAIL] $ERROR_COUNT errors found"
        printf '%s\n' "$ERROR_LOG" | tail -n 5
        ((++FAILED))
    fi

else
    echo "[FAIL] Unable to retrieve system logs"
    ((++FAILED))
fi

if LISTENING_PORTS=$(
    "${SSH_CMD[@]}" "$TARGET_HOST" \
    "ss -lnt" |
    awk 'NR>1 {split($4, a, ":"); print a[length(a)]}'
); then

    OPEN_PORT=(22 80 443)

    for port in "${OPEN_PORT[@]}"; do

        if printf '%s\n' "$LISTENING_PORTS" | grep -qx "$port"; then
            echo "[PASS] Port $port is listening"
            ((++PASSED))
        else
            echo "[FAIL] Port $port is not listening"
            ((++FAILED))
        fi

    done

else
    echo "[FAIL] Unable to retrieve listening ports"
    ((++FAILED))
fi

END_TIME=$(date +%s)
TOTAL_DURATION=$((END_TIME - START_TIME))

echo "================================="
echo "SERVER AUDIT SUMMARY"
echo "================================="
echo "Host: $TARGET_HOST"
echo "Passed: $PASSED"
echo "Warnings: $WARNINGS"
echo "Failed: $FAILED"
echo "Duration: ${TOTAL_DURATION}s"
echo "================================="

if [[ "$FAILED" -gt 0 ]]; then
    echo "More that one failed"
    exit 1
fi




   
