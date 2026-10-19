#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if "$SCRIPT_DIR/collect_logs.sh"; then
    echo "[PASS] Log collection completed"
else
    echo "[FAIL] Log collection failed"
    exit 1
fi

if python3 "$SCRIPT_DIR/python/deployment_report.py"; then
    echo "[PASS] Deployment report completed"
else
    echo "[FAIL] Deployment report failed"
    exit 1
fi

if python3 "$SCRIPT_DIR/python/backup_validatir.py"; then
    echo "[PASS] Backup validation completed"
else
    echo "[FAIL] Backup validator has failed to start"
    exit 1
fi

exit 0