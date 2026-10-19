#!/usr/bin/env bash

set -euo pipefail


SERVICE="${1:-all}"

HEALTHY=0
UNHEALTHY=0

FAILED_SERVICES=()

REDIS_CONTAINER="redis"
RABBITMQ_CONTAINER="rabbitmq"
NGINX_CONTAINER="nginx"
UPTIME_KUMA_CONTAINER="uptime-kuma"

NGINX_URL="http://localhost:8080"
UPTIME_KUMA_URL="http://localhost:3001"

TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"

LOG_DIR="/home/ghost/devops-lab-logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/health_check_${SERVICE}_${TIMESTAMP}.log"

#======================================
#LOGS
#======================================

if ! command -v tee > /dev/null 2>&1; then
    echo " tee is not installed"
    exit 3
fi 

exec > >(tee -a "$LOG_FILE") 2>&1


# ==========================================
# Validate requested service
# ==========================================

case "$SERVICE" in
    all|docker|redis|rabbitmq|nginx|uptime_kuma|fail2ban)
        ;;
    *)
        echo "Error: Invalid service '$SERVICE'" >&2
        exit 2
        ;;
esac


# ==========================================
# Docker
# ==========================================

check_docker() {

    if ! command -v docker > /dev/null 2>&1; then
        echo "[UNHEALTHY] docker - not installed"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("docker")
        return 1
    fi

    if ! docker info > /dev/null 2>&1; then
        echo "[UNHEALTHY] docker - daemon not responding"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("docker")
        return 1
    fi

    echo "[HEALTHY] docker"
    ((++HEALTHY))

    return 0
}


# ==========================================
# Redis
# ==========================================

check_redis() {

    if ! redis_container=$(docker ps -q \
        -f name="$REDIS_CONTAINER" \
        -f status=running 2>/dev/null); then

        echo "[UNHEALTHY] redis - couldn't communicate with Docker"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("redis")
        return
    fi

    if [[ -z "$redis_container" ]]; then
        echo "[UNHEALTHY] redis - container is not running"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("redis")
        return
    fi

    if ! redis_ping=$(docker exec "$REDIS_CONTAINER" \
        redis-cli PING 2>/dev/null); then

        echo "[UNHEALTHY] redis - PING command failed"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("redis")
        return
    fi

    if [[ "$redis_ping" != "PONG" ]]; then
        echo "[UNHEALTHY] redis - did not return PONG"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("redis")
        return
    fi

    echo "[HEALTHY] redis"
    ((++HEALTHY))
}


# ==========================================
# RabbitMQ
# ==========================================

check_rabbitmq() {

    if ! rabbitmq_container=$(docker ps -q \
        -f name="$RABBITMQ_CONTAINER" \
        -f status=running 2>/dev/null); then

        echo "[UNHEALTHY] rabbitmq - couldn't communicate with Docker"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("rabbitmq")
        return
    fi

    if [[ -z "$rabbitmq_container" ]]; then
        echo "[UNHEALTHY] rabbitmq - container is not running"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("rabbitmq")
        return
    fi

    if ! rabbitmq_ping=$(docker exec "$RABBITMQ_CONTAINER" \
        rabbitmq-diagnostics -q ping 2>/dev/null); then

        echo "[UNHEALTHY] rabbitmq - ping command failed"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("rabbitmq")
        return
    fi

    if [[ "$rabbitmq_ping" != "Ping succeeded" ]]; then
        echo "[UNHEALTHY] rabbitmq - unexpected ping response"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("rabbitmq")
        return
    fi

    echo "[HEALTHY] rabbitmq"
    ((++HEALTHY))
}


# ==========================================
# Nginx
# ==========================================

check_nginx() {

    if ! nginx_container=$(docker ps -q \
        -f name="$NGINX_CONTAINER" \
        -f status=running 2>/dev/null); then

        echo "[UNHEALTHY] nginx - couldn't communicate with Docker"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("nginx")
        return
    fi

    if [[ -z "$nginx_container" ]]; then
        echo "[UNHEALTHY] nginx - container is not running"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("nginx")
        return
    fi

    if ! command -v curl > /dev/null 2>&1; then
        echo "[UNHEALTHY] nginx - curl is not installed"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("nginx")
        return
    fi

    if ! nginx_status=$(curl -s \
        -o /dev/null \
        -w "%{http_code}" \
        "$NGINX_URL"); then

        echo "[UNHEALTHY] nginx - couldn't access web page"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("nginx")
        return
    fi

    if [[ "$nginx_status" != "200" &&
          "$nginx_status" != "301" &&
          "$nginx_status" != "302" ]]; then

        echo "[UNHEALTHY] nginx - HTTP status: $nginx_status"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("nginx")
        return
    fi

    echo "[HEALTHY] nginx - HTTP status: $nginx_status"
    ((++HEALTHY))
}


# ==========================================
# Uptime Kuma
# ==========================================

check_uptime_kuma() {

    if ! uptime_kuma_container=$(docker ps -q \
        -f name="$UPTIME_KUMA_CONTAINER" \
        -f status=running 2>/dev/null); then

        echo "[UNHEALTHY] uptime_kuma - couldn't communicate with Docker"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("uptime_kuma")
        return
    fi

    if [[ -z "$uptime_kuma_container" ]]; then
        echo "[UNHEALTHY] uptime_kuma - container is not running"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("uptime_kuma")
        return
    fi

    if ! command -v curl > /dev/null 2>&1; then
        echo "[UNHEALTHY] uptime_kuma - curl is not installed"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("uptime_kuma")
        return
    fi

    if ! uptime_kuma_status=$(curl -s \
        -o /dev/null \
        -w "%{http_code}" \
        "$UPTIME_KUMA_URL"); then

        echo "[UNHEALTHY] uptime_kuma - couldn't access web page"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("uptime_kuma")
        return
    fi

    if [[ "$uptime_kuma_status" != "200" &&
          "$uptime_kuma_status" != "301" &&
          "$uptime_kuma_status" != "302" ]]; then

        echo "[UNHEALTHY] uptime_kuma - HTTP status: $uptime_kuma_status"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("uptime_kuma")
        return
    fi

    echo "[HEALTHY] uptime_kuma - HTTP status: $uptime_kuma_status"
    ((++HEALTHY))
}


# ==========================================
# Fail2ban
# ==========================================

check_fail2ban() {

    fail2ban_status=$(systemctl is-active fail2ban 2>/dev/null || true)

    if [[ "$fail2ban_status" != "active" ]]; then
        echo "[UNHEALTHY] fail2ban - service is not active"
        ((++UNHEALTHY))
        FAILED_SERVICES+=("fail2ban")
        return
    fi

    echo "[HEALTHY] fail2ban"
    ((++HEALTHY))
}


# ==========================================
# Start report
# ==========================================

echo "================================="
echo "DEVOPS LAB HEALTH CHECK"
echo "================================="
echo "Started: $(date)"
echo


# ==========================================
# Run requested checks
# ==========================================

case "$SERVICE" in

    all)
        if check_docker; then
            check_redis
            check_rabbitmq
            check_nginx
            check_uptime_kuma
        else
            echo "Skipping Docker-dependent service checks."
        fi

        check_fail2ban
        ;;

    docker)
        check_docker || true
        ;;

    redis)
        check_redis
        ;;

    rabbitmq)
        check_rabbitmq
        ;;

    nginx)
        check_nginx
        ;;

    uptime_kuma)
        check_uptime_kuma
        ;;

    fail2ban)
        check_fail2ban
        ;;

esac


# ==========================================
# Summary
# ==========================================

echo
echo "================================="
echo "HEALTH CHECK SUMMARY"
echo "================================="
echo "Healthy:   $HEALTHY"
echo "Unhealthy: $UNHEALTHY"

if [[ ${#FAILED_SERVICES[@]} -gt 0 ]]; then
    echo
    echo "Failed services:"

    for failed_service in "${FAILED_SERVICES[@]}"; do
        echo "  - $failed_service"
    done
fi

echo
echo "Completed: $(date)"
echo "================================="


# ==========================================
# Final exit status
# ==========================================

if [[ "$UNHEALTHY" -gt 0 ]]; then
    exit 1
fi

exit 0