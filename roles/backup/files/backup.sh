#!/usr/bin/env bash

set -euo pipefail


# ==========================================
# Arguments
# ==========================================

SRC_DIR="${1:-}"
BACKUP_DEST="${2:-/home/ghost/backups}"

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"
START_TIME="$(date +%s)"


# ==========================================
# Validate source
# ==========================================

if [[ -z "$SRC_DIR" ]]; then
    echo "ERROR: Source directory has not been defined"
    echo "Usage: ./backup.sh /path/to/source [backup_destination]"
    exit 1
fi

if [[ ! -d "$SRC_DIR" ]]; then
    echo "ERROR: Source directory does not exist: $SRC_DIR"
    exit 1
fi


# ==========================================
# Prepare source names
# ==========================================

SOURCE_NAME="$(basename "${SRC_DIR%/}")"

SOURCE_PARENT="$(dirname "${SRC_DIR%/}")"

SERVICE_NAME="$(basename "$SOURCE_PARENT")"


# ==========================================
# Logging
# ==========================================

LOG_DIR="/home/ghost/devops-lab-logs"

mkdir -p "$LOG_DIR"

LOG_FILE="$LOG_DIR/backup_${SERVICE_NAME}_${TIMESTAMP}.log"

exec > >(tee -a "$LOG_FILE") 2>&1

# ==========================================
# Validate source
# ==========================================

if [[ -z "$SRC_DIR" ]]; then
    echo "ERROR: Source directory has not been defined"
    echo "Usage: ./backup.sh /path/to/source [backup_destination]"
    exit 1
fi

if [[ ! -d "$SRC_DIR" ]]; then
    echo "ERROR: Source directory does not exist: $SRC_DIR"
    exit 1
fi


# ==========================================
# Check dependencies
# ==========================================

DEPENDENCIES=(
    tar
    tee
    du
    stat
    cut
    basename
    dirname
    date
)

for dependency in "${DEPENDENCIES[@]}"; do
    if ! command -v "$dependency" > /dev/null 2>&1; then
        echo "[FAIL] $dependency is not installed"
        exit 1
    fi
done

exec > >(tee -a "$LOG_FILE") 2>&1


# ==========================================
# Create backup destination
# ==========================================

if [[ ! -d "$BACKUP_DEST" ]]; then
    echo "Creating backup directory: $BACKUP_DEST"

    if ! mkdir -p "$BACKUP_DEST"; then
        echo "[FAIL] Unable to create backup destination: $BACKUP_DEST"
        exit 1
    fi
fi


# ==========================================
# Prepare backup
# ==========================================

BACKUP_FILE="$BACKUP_DEST/${SERVICE_NAME}-${SOURCE_NAME}-${TIMESTAMP}.tar.gz"

echo "Starting backup of $SRC_DIR..."
echo "Creating backup archive: $BACKUP_FILE"


# ==========================================
# Create backup
# ==========================================

if tar -czf "$BACKUP_FILE" \
    -C "$SOURCE_PARENT" \
    "$SOURCE_NAME"; then

    echo "[PASS] Backup created"
else
    echo "[FAIL] Backup failed"
    exit 1
fi


# ==========================================
# Verify backup
# ==========================================

if [[ ! -f "$BACKUP_FILE" ]]; then
    echo "[FAIL] Backup file was not created"
    exit 1
fi

if tar -tzf "$BACKUP_FILE" > /dev/null 2>&1; then
    echo "[PASS] Backup archive verified"
else
    echo "[FAIL] Backup archive is invalid or corrupted"
    exit 1
fi


# ==========================================
# Backup metrics
# ==========================================

HUMAN_SIZE=$(du -sh "$BACKUP_FILE" | cut -f1)
BYTES_SIZE=$(stat -c%s "$BACKUP_FILE")

END_TIME=$(date +%s)
TOTAL_TIME=$((END_TIME - START_TIME))


# ==========================================
# Final report
# ==========================================

echo
echo "========================================"
echo "BACKUP SUMMARY"
echo "========================================"
echo "Source:      $SRC_DIR"
echo "Backup:      $BACKUP_FILE"
echo "Size:        $HUMAN_SIZE"
echo "Bytes:       $BYTES_SIZE"
echo "Duration:    ${TOTAL_TIME}s"
echo "Status:      PASSED"
echo "Log file:    $LOG_FILE"
echo "========================================"
echo "BACKUP_FILE=$BACKUP_FILE"

exit 0