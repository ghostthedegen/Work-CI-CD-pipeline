#!/usr/bin/env bash

set -euo pipefail

declare -A RECOVERY_ATTEMPTED=()
if [[ -n "${RECOVERY_ATTEMPTED[redis_restart]:-}" ]]; then
    echo "Redis recovery already attempted"
    return 0
fi

read -r -p "Run Redis recovery? [y/N]: " confirm

if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then

    RECOVERY_ATTEMPTED[redis_restart]=1

    docker restart redis

fi 

declare -A SERVICE_STATUS=()
    SERVICE_STATUS[redis]="healthy"
    SERVICE_STATUS[rabbitmq]="unhealthy"
    SERVICE_STATUS[ssh]="healthy"
