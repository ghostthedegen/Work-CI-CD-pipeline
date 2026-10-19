#!/usr/bin/env bash

set -euo pipefail

FILE_CHECK="${1:-/}"
WARNING_THRESHOLD="${2:-80}"
CRITICAL_THRESHOLD="${3:-90}"

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"

LOG_DIR="/home/ghost/devops-lab-logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/disk_monitor_${TIMESTAMP}.log"

#======================================
#VALIDATE ARGUMENTS
#======================================

if [[ ! "$CRITICAL_THRESHOLD" =~ ^[0-9]+$ ]]; then
    echo "Critical threshold must contain digits only"
    exit 3
elif (( CRITICAL_THRESHOLD < 1 || CRITICAL_THRESHOLD > 100 )); then
    echo "Critical threshold must be between 1 and 100"
    exit 3
fi

if [[ ! "$WARNING_THRESHOLD" =~ ^[0-9]+$ ]]; then
    echo "Warning threshold must contain digits only"
    exit 3
elif (( WARNING_THRESHOLD < 1 || WARNING_THRESHOLD > 100 )); then
    echo "Warning threshold must be between 1 and 100"
    exit 3
fi

if [[ "$WARNING_THRESHOLD" -ge "$CRITICAL_THRESHOLD" ]]; then
    echo "Warning threshold should not be greater than the critical threshold"
    exit 3
else
    echo "Warning threhold is fine"
fi

if [[ ! -d "$FILE_CHECK" ]]; then
    echo "Invalid mount point"
    exit 3
fi

if ! command -v df > /dev/null 2>&1; then
    echo "df is not installed"
    exit 3
fi

if ! command -v awk > /dev/null 2>&1; then
    echo " awk is not installed"
    exit 3
fi

#======================================
#LOGS
#======================================

if ! command -v tee > /dev/null 2>&1; then
    echo " tee is not installed"
    exit 3
fi 

exec > >(tee -a "$LOG_FILE") 2>&1

#======================================
#RUN TEST
#======================================

START_TIME=$(date +%s)
START_TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

echo "======================================"
echo "Starting test: '$START_TIMESTAMP'"

DISK_USAGE=$(df -h "$FILE_CHECK" | awk 'NR==2 {gsub(/%/, "", $5); print $5}')
AVAILABLE_SPACE=$(df -h "$FILE_CHECK" | awk 'NR==2 { print $4}')

echo "========================"
echo "DISK USAGE REPORT"
echo "========================"
echo "Mount point: '$FILE_CHECK'"
echo "Disk usage: '${DISK_USAGE}%'"
echo "Available space: '$AVAILABLE_SPACE'"
echo "Threshold: ${WARNING_THRESHOLD}%/${CRITICAL_THRESHOLD}%"
echo "========================"

#======================================
#RUN TEST
#======================================

END_TIME=$(date +%s)
TOTAL_TIME=$((END_TIME - START_TIME))

echo "========================"
echo "Total_time: $TOTAL_TIME"
echo "========================"

if [[ "$DISK_USAGE" -ge "$CRITICAL_THRESHOLD" ]]; then
    echo "[FAIL] Disk usage has reached the threshold"
    exit 2
elif [[ "$DISK_USAGE" -ge "$WARNING_THRESHOLD" ]]; then
    echo "[WARNING] Disk usage has reached the warning threshold"
    exit 1
else 
    echo "[PASS] Threshold is within limits"
    exit 0
fi