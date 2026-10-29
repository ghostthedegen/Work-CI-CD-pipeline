#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# VARIABLES
# ============================================================

TARGET_SERVER="${1:-}"
SSH_TIMEOUT="${2:-5}"
WARNING_THRESHOLD="${3:-80}"
CRITICAL_THRESHOLD="${4:-90}"
LOG_LINES="${5:-100}"

PASSED=0
WARNING=0
FAILED=0

START_TIME=$(date +%s)
TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)

LOG_DIR="/home/ghost/devops-lab-logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR"/"deployment_readiness"${TIMESTAMP}".log"

# ============================================================
# BASIC SETUP
# ============================================================

exec > >(tee -a "$LOG_FILE") 2>&1

# ============================================================
# FUNCTIONS
# ============================================================

check_dependencies(){
    local dependency="$1"

    if command -v "$dependency" > /dev/null 2>&1; then
        echo "[PASS] Dependency available: $dependency"
        return 0
    else 
        echo "[FAIL] Dependency can not be found: $dependency"
        return 1
    fi
} 

check_metric(){

    local name="$1"
    local value="$2"\

    if [[ ! "$value" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] Unable to determine $name usage"
        ((++FAILED))
        return 1
    fi

    if [[ "$value" -ge "$CRITICAL_THRESHOLD" ]]; then
        echo "[FAIL] $name usage: ${value}%/${CRITICAL_THRESHOLD}%"
        ((++FAILED))
    
    elif [[ "$value" -ge "$WARNING_THRESHOLD" ]]; then
        echo "[WARNING] $name usage: ${value}%"
        ((++WARNING))

    else
        echo "[PASS] $name usage: ${value}%"
        ((++PASSED))
    fi
}

check_service() {
    local service="$1"

    if "${SSH_CMD[@]}" "$TARGET_SERVER" \
        "systemctl is-active --quiet $service" > /dev/null 2>&1; then

        echo "[PASS] Service $service is running"
        ((++PASSED))
        return 0

    else
        echo "[FAIL] Service $service is not running"
        ((++FAILED))
        return 1
    fi
}


check_port() {
    local port="$1"

    if printf '%s\n' "$LISTENING_PORTS" | grep -qx "$port"; then
        echo "[PASS] Port $port is listening"
        ((++PASSED))
        return 0

    else
        echo "[FAIL] Port $port is not listening"
        ((++FAILED))
        return 1
    fi
}

# ============================================================
# STARTING
# ============================================================

START_TIME="$(date +%s)"

echo "============================================================"
echo "STARTING TEST"
echo "============================================================"
echo "START TIME: $START_TIME"
echo "TIMESTAMP: $TIMESTAMP"
echo "TARGET_SERVER: $TARGET_SERVER"


# ============================================================
# ARGUMENT VALIDATION
# ============================================================

if [[ -z "$TARGET_SERVER" ]]; then
    echo "Target server was not supplied"
    exit 1
fi

if [[ ! "$SSH_TIMEOUT" =~ ^[0-9]+$ ]]; then
    echo "The Timeout must be a number"
    exit 1
fi

if [[ ! "$WARNING_THRESHOLD" =~ ^[0-9]+$ ]]; then
    echo "The WARNING THRESHOLD must be a number"
    exit 1
fi

if [[ ! "$CRITICAL_THRESHOLD" =~ ^[0-9]+$ ]]; then
    echo "The CRITICAL THRESHOLD must be a number"
    exit 1
fi

if [[ "$WARNING_THRESHOLD" -ge "$CRITICAL_THRESHOLD" ]]; then
    echo "warning must not be larger than the critical threshold"
    exit 1
fi

DEPENDENCIES=(
    ssh
    ping
    awk
    grep
    tail
    date
)

for dependency in "${DEPENDENCIES[@]}"; do
    if ! check_dependencies "$dependency"; then
        echo "[FAIL] $dependency is not available" 
        exit 1
    fi
done

echo 

# ============================================================
# SSH CONFIGURATION
# ============================================================

SSH_CMD=(
    ssh
    -o BatchMode=yes
    -o ConnectTimeout="$SSH_TIMEOUT"
)

# ============================================================
# NETWORK CONNECTIVITY
# ============================================================

if ping -c 2 "$TARGET_SERVER" > /dev/null 2>&1; then
    echo "[PASS] $TARGET_SERVER responds to ping"
    ((++PASSED))
else
    echo "[FAIL] $TARGET_SERVER does not respond to ping"
    ((++FAILED))
fi


SSH_AVAILABLE=0

if "${SSH_CMD[@]}" "$TARGET_SERVER" true > /dev/null 2>&1; then
    echo "[PASS] SSH connection successful"
    ((++PASSED))
    SSH_AVAILABLE=1
else
    echo "[FAIL] SSH connection failed"
    ((++FAILED))
fi

echo

# ============================================================
# REMOTE CHECKS
# ============================================================

if [[ "$SSH_AVAILABLE" -eq 1 ]]; then

    # --------------------------------------------------------
    # DOCKER INSTALLED
    # --------------------------------------------------------

    if "${SSH_CMD[@]}" "$TARGET_SERVER" command -v docker; then
        echo "[PASS] Docker is installed"
        ((++PASSED))
        
    else 
        echo "[FAIL] Docker is not installed"
        ((++FAILED))
        exit 1
    fi 

    if "${SSH_CMD[@]}" "$TARGET_SERVER" systemctl is-active --quiet docker; then
        echo "[PASS] Docker is running"
        ((++PASSED))
       
    else
        echo "[FAIL] Docker is not running"
        ((++FAILED))
        exit 1
    fi

    # --------------------------------------------------------
    # DISK CHECK
    # --------------------------------------------------------

    if DISK_USAGE=$(
        "${SSH_CMD[@]}" "$TARGET_SERVER" \
        "df -P /" |
        awk 'NR==2 {gsub (/%/, "", $5); print $5}'
    ); then

        check_metric "Disk" "$DISK_USAGE"

    else
        echo "[FAIL] Unable to retrieve disk usage"
        ((++FAILED))
    fi

    # --------------------------------------------------------
    # MEMORY CHECK
    # --------------------------------------------------------

    if MEMORY_USAGE=$(
        "${SSH_CMD[@]}" "$TARGET_SERVER" \
        "free -m | awk '/Mem:/ {print int(\$3/\$2 * 100)}'"
    ); then
        check_metric "Memory" "$MEMORY_USAGE"
    else
        echo "[FAIL] Unable to retrieve memory usage"
        ((++FAILED))
    fi

    # --------------------------------------------------------
    # CPU CHECK
    # --------------------------------------------------------

    # --------------------------------------------------------
# CPU CHECK
# --------------------------------------------------------

    get_remote_cpu_usage() {

        "${SSH_CMD[@]}" "$TARGET_SERVER" '
            read_cpu_stats() {
                read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat

                CPU_IDLE=$((idle + iowait))
                CPU_TOTAL=$((user + nice + system + idle + iowait + irq + softirq + steal))
            }

            read_cpu_stats

            PREV_IDLE="$CPU_IDLE"
            PREV_TOTAL="$CPU_TOTAL"

            sleep 1

            read_cpu_stats

            IDLE_DIFF=$((CPU_IDLE - PREV_IDLE))
            TOTAL_DIFF=$((CPU_TOTAL - PREV_TOTAL))

            if [[ "$TOTAL_DIFF" -gt 0 ]]; then
                echo $((100 * (TOTAL_DIFF - IDLE_DIFF) / TOTAL_DIFF))
            else
                echo 0
            fi
        '
    }


    CPU_HIGH_COUNT=0
    CPU_SAMPLES=()

    for attempt in {1..3}; do

        if CPU_USAGE="$(get_remote_cpu_usage)"; then

            CPU_SAMPLES+=("$CPU_USAGE")

            if [[ "$CPU_USAGE" -ge "$CRITICAL_THRESHOLD" ]]; then
                ((++CPU_HIGH_COUNT))
            fi

        else
            echo "[FAIL] Unable to retrieve CPU usage"
            ((++FAILED))
            CPU_HIGH_COUNT=3
            break
        fi

    done


    if [[ "$CPU_HIGH_COUNT" -ge 2 ]]; then

        echo "[FAIL] CPU usage remained high: ${CPU_SAMPLES[*]}%"
        ((++FAILED))

    elif [[ "$CPU_HIGH_COUNT" -eq 1 ]]; then

        echo "[WARNING] CPU usage had a temporary spike: ${CPU_SAMPLES[*]}%"
        ((++WARNING))

    else

        echo "[PASS] CPU usage: ${CPU_SAMPLES[*]}%"
        ((++PASSED))

    fi

    # --------------------------------------------------------
    # FAILED SYSTEMD SERVICES
    # --------------------------------------------------------

    if FAILED_SERVICE=$(
        "${SSH_CMD[@]}" "$TARGET_SERVER" \
        "systemctl list-units --state=failed --no-legend --no-pager | wc -l"
    ); then

        if [[ "$FAILED_SERVICE" -eq 0 ]]; then
            echo "[PASS] No failed service"
            ((++PASSED))
        else
            echo "[FAIL] $FAILED_SERVICE systemd service(s) failed"

            "${SSH_CMD[@]}" "$TARGET_SERVER" \
                "systemctl list-units --state=failed --no-legend --no-pager"

            ((++FAILED))
        fi
    else
        echo "[FAIL] unable to retrieve services"
        ((++FAILED))
    fi
fi

# ========================================================
# CONTAINER AUDIT
# ========================================================

if ALL_CONTAINER=$(
    "${SSH_CMD[@]}" "$TARGET_SERVER" sudo -n docker ps -a -q
); then

    if RUNNING_CONTAINER=$(
        "${SSH_CMD[@]}" "$TARGET_SERVER" sudo -n docker ps -q
    ); then

        TOTAL_CONTAINER=$(
            awk 'NF {count ++} END {print count+0}' <<< "$ALL_CONTAINER"
        )

        RUNNING_CONTAINER=$(
            awk 'NF {count ++} END {print count+0}' <<< "$RUNNING_CONTAINER"
        )

        if [[ "$TOTAL_CONTAINER" -eq 0 ]]; then
            echo "[WARNING] No Docker containers found"
            ((++WARNING))

        elif [[ "$TOTAL_CONTAINER" -eq "$RUNNING_CONTAINER" ]]; then
            echo "[PASS] All containers are running"
            ((++PASSED))
        else 
            echo "[WARNING] "$RUNNING_CONTAINER"/"$TOTAL_CONTAINER" conatiner are running"
            ((++WARNING))
        fi

    else 
        echo "[FAIL] Couldn't retrieve the running containers"
        ((++FAILED))
    fi

else
    echo "[FAIL] Couldn't retrieve any running container"
    ((++FAILED))
fi

REQUIRED_CONTAINERS=(
    lab-nginx
    nginx-backend
    redis
    rabbitmq
    uptime-kuma
)

for running_con in "${REQUIRED_CONTAINERS[@]}"; do

    CONTAINER_STATE=$(
        "${SSH_CMD[@]}" "$TARGET_SERVER" \
        "sudo -n docker inspect -f '{{.State.Running}}' '$running_con'" \
        2>/dev/null || true
    )

    if [[ "$CONTAINER_STATE" == "true" ]]; then
        echo "[PASS] $running_con is running"
        ((++PASSED))
    else
        echo "[FAIL] $running_con is not running"
        ((++FAILED))
    fi

done

# ========================================================
# REQUIRED SERVICES
# ========================================================

REQUIRED_SERVICES=(
        docker
        fail2ban
        ssh
    )

for service in "${REQUIRED_SERVICES[@]}"; do
    check_service "$service" || true
done

# ========================================================
# SYSTEM LOG AUDIT
# ========================================================

if ERROR_COUNT=$(
    "${SSH_CMD[@]}" "$TARGET_SERVER" \
    "sudo -n tail -n $LOG_LINES /var/log/syslog | awk 'BEGIN {IGNORECASE=1} /error/ {count++} END {print count+0}'"
); then

    if [[ "$ERROR_COUNT" -eq 0 ]]; then
        echo "[PASS] No errors found"
        ((++PASSED))

    elif [[ "$ERROR_COUNT" -lt 5 ]]; then
        echo "[WARNING] $ERROR_COUNT error(s) found"
        ((++WARNING))

    else
        echo "[FAIL] $ERROR_COUNT error(s) found"
        ((++FAILED))
    fi

else
    echo "[FAIL] Unable to read /var/log/syslog"
    ((++FAILED))
fi

# ========================================================
# LISTENING PORTS
# ========================================================

if LISTENING_PORTS=$(
    "${SSH_CMD[@]}" "$TARGET_SERVER" "ss -lntH" |
    awk '{
    split($4, a, ":")
    print a[length(a)]
    }'
); then

    REQUIRED_PORTS=(
            22
            6379
            5672
            15672
            8080
            3001
        )

    for ports in "${REQUIRED_PORTS[@]}"; do
        check_port "$ports" || true
    done
else
    echo "[FAIL] Unable to retrieve listening ports"
    ((++FAILED))
fi



# ============================================================
# DURATION
# ============================================================

END_TIME=$(date +%s)
TOTAL_DURATION=$((END_TIME - START_TIME))

# ============================================================
# FINAL SUMMARY
# ============================================================

echo "========================================="
echo " SERVER DEPLOYMENT SUMMARY"
echo "========================================="
echo "Host:       $TARGET_SERVER"
echo "Passed:     $PASSED"
echo "Warnings:   $WARNING"
echo "Failed:     $FAILED"
echo "Duration:   ${TOTAL_DURATION}s"
echo "Log file:   $LOG_FILE"
echo "========================================="

# ============================================================
# FINAL EXIT CODE
# ============================================================

if [[ "$FAILED" -gt 0 ]]; then
    echo "More than 1 fails"
    exit 1
elif [[ "$WARNING" -gt 0 ]]; then
    echo "More than 1 warning"
    exit 2
else
    echo "No fails"
    exit 0
fi