#!/usr/bin/env bash

set -euo pipefail

RETENTION_DAYS=7

SERVERS=(
    "devops1:192.168.56.111"
    "devops2:192.168.56.112"
)

DEST_DIR="${1:-/home/ghost/ansible-devops-lab/collected_logs}"

mkdir -p "$DEST_DIR"

echo "Checking for logs older than $RETENTION_DAYS days..."

find "$DEST_DIR" \
    -type f \
    -name "*.log" \
    -mmin +$((RETENTION_DAYS * 1440)) \
    -print \
    -delete

REMOTE_LOG_DIR="/home/ghost/devops-lab-logs"

SUCCESS=0
FAILED=0

DEPENDENCIES=(
    ssh
    scp
    ping
)

for dependency in "${DEPENDENCIES[@]}"; do
    if ! command -v "$dependency" > /dev/null 2>&1; then
        echo "$dependency is not installed"
        exit 1
    fi
done


for server in "${SERVERS[@]}"; do
    server_name="${server%%:*}"
    server_ip="${server#*:}"

    mkdir -p "$DEST_DIR"/"${server_name}"

    if ping -c 2 "$server_ip" > /dev/null 2>&1; then
        echo "[PASS] $server_ip is reachable"
        ((++SUCCESS))
    else
        echo "[FAIL] $server_ip is unreachable"
        ((++FAILED))
        continue
    fi

    SSH_CMD=(
        ssh
        -o ConnectTimeout=5 
        -o BatchMode=yes
    )

    if "${SSH_CMD[@]}" "ghost@$server_ip" "test -d '$REMOTE_LOG_DIR'"; then
        echo "Success: The directory "${REMOTE_LOG_DIR}" exists on the remote server."
        ((++SUCCESS))
    else
        echo "Error: The directory "${REMOTE_LOG_DIR}" does not exist (or connection failed)." >&2
        ((++FAILED))
        continue
    fi

    if scp -r "ghost@${server_ip}:${REMOTE_LOG_DIR}/." "$DEST_DIR/${server_name}/"; then
        echo "[PASS] Files transferred"
        ((++SUCCESS))
    else
        echo "[FAIL] Failed to transfer files"
        ((++FAILED))
    fi

    echo "Name: $server_name"
    echo "IP: $server_ip"
done

echo "========================================"
echo "LOG COLLECTION SUMMARY"
echo "========================================"
echo "Successful: $SUCCESS" 
echo "Failed: $FAILED"     
echo "Destination: $DEST_DIR"
echo "========================================"


if [ "$FAILED" -gt 0 ]; then
    echo "More than 1 failed"
    exit 1
else
    echo "No error: Exiting"
    exit 0
fi


