#!/bin/bash

set -euo pipefail

CONFIG_DIR="${1:-/opt/redis/config}"
MODE="${2:-safe}"
TARGET_KEYS_RAW="${3:-}"
TARGET_KEYS=()

KEYS_SET=0
KEYS_SKIPPED=0
KEYS_FAILED=0

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"
START_TIME=$(date +%s)

LOG_DIR="/home/ghost/devops-lab-logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/inject_config_${TIMESTAMP}.log"

exec > >(tee -a "$LOG_FILE") 2>&1


# Split comma-separated target keys into an array
if [[ -n "$TARGET_KEYS_RAW" ]]; then
    IFS=',' read -r -a TARGET_KEYS <<< "$TARGET_KEYS_RAW"
fi


# Validate mode
if [[ "$MODE" != "force" && "$MODE" != "safe" ]]; then
    echo "Use safe or force"
    exit 1
fi

DEPENDENCIES=(
    docker
    jq
    basename
    sed
    tr
    tee
)

check_dependencies() {

    for dependency in "${DEPENDENCIES[@]}"; do 
        if ! command -v "$dependency" > /dev/null 2>&1; then
            echo "$dependency is not installed"
            exit 1
        fi
    done

}


check_dependencies

if ! docker exec redis redis-cli PING > /dev/null 2>&1; then
    echo "[FAIL] Redis health check failed"
    exit 1
fi


# Check config directory
if [[ ! -d "$CONFIG_DIR" ]]; then
    echo "Error: Directory does not exist"
    exit 1
fi

#Check if theres a json file

JSON_FILES=("$CONFIG_DIR"/*.json)

if [[ ! -e "${JSON_FILES[0]}" ]]; then
    echo "[FAIL] No JSON files found in $CONFIG_DIR"
    exit 1
fi


# Process JSON files
for file_path in "${JSON_FILES[@]}"; do

    file_name=$(basename "$file_path")

    base_name=$(echo "$file_name" | sed 's/\.json$//')

    redis_key=$(echo "$base_name" | tr '_' ':' | tr '[:upper:]' '[:lower:]')

    echo "Processed configuration file: $redis_key"


    # Selective key matching
    if [[ ${#TARGET_KEYS[@]} -gt 0 ]]; then

        match_found=false

        for target_key in "${TARGET_KEYS[@]}"; do

            if [[ "$redis_key" == "$target_key" ]]; then
                match_found=true
                break
            fi

        done

        if [[ "$match_found" == false ]]; then
            continue
        fi
    fi


    # Validate JSON
    if compact_json=$(jq -c . "$file_path" 2>/dev/null); then
        echo "PASS: '$file_name' contains valid JSON"
    else
        echo "FAILED: '$file_name' contains invalid JSON"
        ((++KEYS_FAILED))
        continue
    fi


    # Safe mode
    if [[ "$MODE" == "safe" ]]; then

        if key_exists=$(docker exec redis redis-cli EXISTS "$redis_key" 2>/dev/null); then
            :
        else
            echo "FAILED to check existing key: $redis_key"
            ((++KEYS_FAILED))
            continue
        fi

        if [[ "$key_exists" == "1" ]]; then
            echo "Skipped existing: $redis_key"
            ((++KEYS_SKIPPED))
            continue
        fi

        if docker exec redis redis-cli JSON.SET "$redis_key" '$' "$compact_json" > /dev/null 2>&1; then
            echo "Set new key: $redis_key"
            ((++KEYS_SET))
        else
            echo "FAILED to set: $redis_key"
            ((++KEYS_FAILED))
        fi
    fi


    # Force mode
    if [[ "$MODE" == "force" ]]; then

        if docker exec redis redis-cli JSON.SET "$redis_key" '$' "$compact_json" > /dev/null 2>&1; then
            echo "Force set: $redis_key"
            ((++KEYS_SET))
        else
            echo "FAILED to force set: $redis_key"
            ((++KEYS_FAILED))
        fi

    fi

done

END_TIME=$(date +%s)
TOTAL_DURATION=$((END_TIME - START_TIME))


echo
echo "=== Injection Summary ==="

echo "Keys set:     $KEYS_SET"
echo "Keys skipped: $KEYS_SKIPPED"
echo "Keys failed:  $KEYS_FAILED"
echo "Duration:     ${TOTAL_DURATION}s"
echo "Log file:     $LOG_FILE"

if [[ "$KEYS_FAILED" -gt 0 ]]; then
    echo "WARNING: Some keys failed"
    exit 1
fi

echo "Config injection complete"
echo "=========================="