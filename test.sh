#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd)"
echo "Script directory: $SCRIPT_DIR"

ROLE="all"
TEST_TIMEOUT="20m"
MAX_ATTEMPTS="5"
TIMESTAMP="$(date +%Y-%m-%d_%H-%M-%S)"
LIST_ROLES="0"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --role)
      shift

      if [[ $# -eq 0 || "$1" == --* ]]; then
        echo "Error: --role requires a value"
        exit 1
      fi

      ROLE="$1"
      shift
      ;;

    --timeout)
      shift

      if [[ $# -eq 0 || "$1" == --* ]]; then
        echo "Error: --timeout requires a value"
        exit 1
      fi

      TEST_TIMEOUT="$1"

      if [[ ! "$TEST_TIMEOUT" =~ ^[1-9][0-9]*[smh]$ ]]; then
        echo "Error: --timeout must look like 30s, 5m, or 1h"
        exit 1
      fi

      shift
      ;;

    --retries)
      shift

      if [[ $# -eq 0 || "$1" == --* ]]; then
        echo "Error: --retries requires a value"
        exit 1
      fi

      MAX_ATTEMPTS="$1"

      if [[ ! "$MAX_ATTEMPTS" =~ ^[1-9][0-9]*$ ]]; then
        echo "Error: --retries must be a number greater than 0"
        exit 1
      fi

      shift
      ;;

    --help|-h)
      echo "Usage: ./test.sh [options]"
      echo "--role ROLE       Role to test"
      echo "--timeout TIME    Test timeout"
      echo "--retries NUMBER  Number of attempts"
      echo "--help            Show this help"
      echo "--list            List available roles"
      exit 0
      ;;

    --list|-l)
      LIST_ROLES=1
      shift
      ;;

    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

if [[ ! "$MAX_ATTEMPTS" =~ ^[1-9][0-9]*$ ]]; then
  echo "Error: --retries must be a number"
  exit 1
fi

echo "Role selected: $ROLE"
echo "Timeout selected: $TEST_TIMEOUT"

LOG_DIR="$SCRIPT_DIR/test-results"

mkdir -p "$LOG_DIR"

find "$LOG_DIR" -type f -name "*.log" -mtime +1 -delete

ROLES=()

check_dependencies() {

  if ! command -v molecule >/dev/null 2>&1; then
    echo "error: Molecule is not installed"
    exit 1
  fi

  if ! command -v ansible >/dev/null 2>&1; then
    echo "error: Ansible is not installed"
    exit 1
  fi

  if ! command -v docker >/dev/null 2>&1; then
    echo "error: Docker is not installed"
    exit 1
  fi

  if ! command -v ansible-playbook >/dev/null 2>&1; then
    echo "error: ansible-playbook is not installed"
    exit 1
  fi
}

check_dependencies

while IFS= read -r molecule_file; do
  role_name="$(basename "$(dirname "$(dirname "$(dirname "$molecule_file")")")")"
  ROLES+=("$role_name")
done < <(find "$SCRIPT_DIR/roles" -type f -name "molecule.yml")

if [[ "$LIST_ROLES" -eq 1 ]]; then
  echo "Available roles:"

  for role in "${ROLES[@]}"; do
    echo "$role"
  done

  exit 0
fi

if [[ "$ROLE" != "all" ]]; then
  role_found=0

  for role in "${ROLES[@]}"; do
    if [[ "$role" == "$ROLE" ]]; then
      role_found=1
      break
    fi
  done

  if [[ "$role_found" -eq 0 ]]; then
    echo "Unknown role: $ROLE"
    exit 1
  fi
fi

handle_interrupt() {
  echo
  echo "Test run interrupted"
  exit 130
}

trap handle_interrupt INT

print_run_config() {
  echo "=========================="
  echo "Test Configuration"
  echo "Role: $ROLE"
  echo "Timeout: $TEST_TIMEOUT"
  echo "Attempts: $MAX_ATTEMPTS"
  echo "=========================="
}

print_run_config

run_test() {
  local role="$1"
  local role_dir="$SCRIPT_DIR/roles/$role"
  local molecule_dir="$role_dir/molecule/default"
  local target_file="$LOG_DIR/${role}-${TIMESTAMP}.log"
  local max_attempts="$MAX_ATTEMPTS"
  local delay=5
  local test_rc=0
  local start_time
  local end_time
  local duration

  if [[ ! -d "$role_dir" ]]; then
    echo "Role doesn't exist: $role"
    return 1
  fi

  if [[ ! -d "$molecule_dir" ]]; then
    echo "Molecule doesn't exist: $role"
    return 1
  fi

  echo "Starting Molecule test: $role" | tee "$target_file"
  echo "Testing role: $role"

  start_time=$(date +%s)

(
  cd "$role_dir"

  for ((attempt=1; attempt<=max_attempts; attempt++)); do

    echo "Running attempt $attempt/$max_attempts" | tee -a "$target_file"

    if timeout "$TEST_TIMEOUT" molecule test 2>&1 | tee -a "$target_file"; then
      echo "Molecule complete" | tee -a "$target_file";
      break

    else
      pipe_status=("${PIPESTATUS[@]}")
      molecule_rc="${pipe_status[0]}"
      tee_rc="${pipe_status[1]}"

      if [[ "$tee_rc" -ne 0 ]]; then
        echo "Failed to log issue: $role"
      exit "$tee_rc"
      fi

      if [[ "$molecule_rc" -eq 124 ]]; then
        echo "Test timed out: $role" | tee -a "$target_file"
      elif [[ "$molecule_rc" -ne 0 ]]; then
        echo "Test failed: $role" | tee -a "$target_file"
      fi

       if (( attempt < max_attempts )); then
        echo "Retrying in ${delay}s..." | tee -a "$target_file"
        sleep "$delay"
        continue
      fi

      echo "All $max_attempts attempts failed: $role" | tee -a "$target_file"
      exit "$molecule_rc"
      fi

  done
) || test_rc=$?

  end_time=$(date +%s)
  duration=$((end_time - start_time))
  minutes=$((duration / 60))
  seconds=$((duration % 60))
    ROLE_DURATIONS["$role"]="${minutes}m ${seconds}s"
  echo "${ROLE_DURATIONS[$role]}" | tee -a "$target_file"

  if [[ "$test_rc" -ne 0 ]]; then
    return "$test_rc"
  fi

  echo "Tests passed: $role" | tee -a "$target_file"
  return 0
}

run_deployment_readiness(){

  local target_file="$LOG_DIR/deployment_readiness-${TIMESTAMP}.log"

    echo
    echo "================================="
    echo "RUNNING DEPLOYMENT READINESS"
    echo "================================="

    if ansible-playbook "$SCRIPT_DIR/playbooks/site.yml" --tags deployment_readiness 2>&1 | tee -a "$target_file"; then
      echo "[PASS] Deployment readiness" | tee -a "$target_file"
      return 0
    else
      echo "[FAIL] Deployment readiness" | tee -a "$target_file"
      return 1
    fi
}


run_redis_inject(){

  local target_file="$LOG_DIR/redis_inject-${TIMESTAMP}.log"

    echo
    echo "================================="
    echo "RUNNING REDIS INJECT"
    echo "================================="

    if ansible-playbook "$SCRIPT_DIR/playbooks/site.yml" --tags redis_inject 2>&1 | tee -a "$target_file"; then
      echo "[PASS] Redis inject" | tee -a "$target_file"
      return 0
    else
      echo "[FAIL] Redis inject" | tee -a "$target_file"
      return 1
    fi
}

run_health_check(){

  local target_file="$LOG_DIR/health_check-${TIMESTAMP}.log"

    echo
    echo "================================="
    echo "RUNNING HEALTH CHECK"
    echo "================================="

    if ansible-playbook "$SCRIPT_DIR/playbooks/site.yml" --tags health_check 2>&1 | tee -a "$target_file"; then
      echo " [PASS] Health check" | tee -a "$target_file"
      return 0
    else 
      echo "[FAIL] Health check" | tee -a "$target_file"
      return 1
    fi
}

run_backup(){

  local target_file="$LOG_DIR/backup-${TIMESTAMP}.log"

    echo
    echo "================================="
    echo "RUNNING BACKUP"
    echo "================================="

    if ansible-playbook "$SCRIPT_DIR/playbooks/site.yml" --tags backup 2>&1 | tee -a "$target_file"; then
      echo " [PASS] backup" | tee -a "$target_file"
      return 0
    else 
      echo "[FAIL] backup" | tee -a "$target_file"
      return 1
    fi
}

run_deploy(){

  local target_file="$LOG_DIR/deploy_precheck-${TIMESTAMP}.log"

    echo
    echo "================================="
    echo "RUNNING DEPLOY PRECHECK"
    echo "================================="

    if ansible-playbook "$SCRIPT_DIR/playbooks/site.yml" --tags deploy_precheck 2>&1 | tee -a "$target_file"; then
      echo " [PASS] deploy precheck" | tee -a "$target_file"
      return 0
    else 
      echo "[FAIL] deploy precheck" | tee -a "$target_file"
      return 1
    fi
}

HEALTH_CHECK_STATUS="SKIPPED"
DEPLOY_PRECHECK_STATUS="SKIPPED"
BACKUP_STATUS="SKIPPED"
DEPLOYMENT_READINESS_STATUS="SKIPPED"
REDIS_INJECT_STATUS="SKIPPED"

deploy_check_failed=0
backup_failed=0
deployment_readiness_failed=0
redis_inject_failed=0

passed=0
failed=0

FAILED_ROLES=()
declare -A ROLE_DURATIONS=()
declare -A ROLE_STATUS=()
declare total_minutes

total_start_time=$(date +%s)

if [[ "$ROLE" == "all" ]]; then

  if run_deploy; then
    DEPLOY_PRECHECK_STATUS="PASSED"
  else
    DEPLOY_PRECHECK_STATUS="FAILED"
    deploy_check_failed=1
  fi

  if run_backup; then
    BACKUP_STATUS="PASSED"
  else
    BACKUP_STATUS="FAILED"
    backup_failed=1
  fi

fi

if [[ "$ROLE" == "all" ]]; then
  for role in "${ROLES[@]}"; do
    if run_test "$role"; then
      ROLE_STATUS["$role"]="PASSED"
      echo "SUCCESS: Role '$role' completed"
      ((++passed))
    else
      echo "FAILURE: Role '$role' failed."
      ROLE_STATUS["$role"]="FAILED"
      ((++failed))
      echo "=== PRINTING LAST 20 LINES OF LOG FOR TRIAGE ==="
      tail -n 20 "$LOG_DIR/${role}-${TIMESTAMP}.log"
      echo "================================================"
      FAILED_ROLES+=("$role")
    fi
done

else

  if run_test "$ROLE"; then
    echo "SUCCESS: Role '$ROLE' completed."
    ROLE_STATUS["$ROLE"]="PASSED"
    ((++passed))
  else
    ROLE_STATUS["$ROLE"]="FAILED"
    echo "FAILURE: Role '$ROLE' failed."
    ((++failed))
    echo "=== PRINTING LAST 20 LINES OF LOG FOR TRIAGE ==="
    tail -n 20 "$LOG_DIR/${ROLE}-${TIMESTAMP}.log"
    echo "================================================"
    FAILED_ROLES+=("$ROLE")
  fi

fi

if [[ "$ROLE" == "all" ]]; then

  if run_deployment_readiness; then
    DEPLOYMENT_READINESS_STATUS="PASSED"
  else
    DEPLOYMENT_READINESS_STATUS="FAILED"
    deployment_readiness_failed=1
  fi

  if run_redis_inject; then
    REDIS_INJECT_STATUS="PASSED"
  else
    REDIS_INJECT_STATUS="FAILED"
    redis_inject_failed=1
  fi

fi

health_check_failed=0

if [[ "$ROLE" == "all" ]]; then
  if run_health_check; then
    HEALTH_CHECK_STATUS="PASSED"
  else
    HEALTH_CHECK_STATUS="FAILED"
    health_check_failed=1
  fi
fi

total_end_time=$(date +%s)

total_duration=$((total_end_time - total_start_time))
total_minutes=$((total_duration / 60))
total_seconds=$((total_duration % 60))

echo "===================================="
printf "%-15s %-8s %s\n" "ROLE" "STATUS" "DURATION"
echo "===================================="

if [[ "$ROLE" == "all" ]]; then
  for role in "${ROLES[@]}"; do
    printf "%-15s %-8s %s\n" "$role" "${ROLE_STATUS[$role]}" "${ROLE_DURATIONS[$role]}"
  done
else
  printf "%-15s %-8s %s\n" "$ROLE" "${ROLE_STATUS[$ROLE]}" "${ROLE_DURATIONS[$ROLE]}"
fi

echo "===================================="
echo "Health Check: $HEALTH_CHECK_STATUS"
echo "Backup: $BACKUP_STATUS"
echo "Deploy precheck: $DEPLOY_PRECHECK_STATUS"
echo "Deployment readiness: $DEPLOYMENT_READINESS_STATUS"
echo "Redis inject: $REDIS_INJECT_STATUS"
echo "Passed: $passed"
echo "Failed: $failed"
echo "Total Duration: ${total_minutes}m ${total_seconds}s"
echo "===================================="

if (( failed > 0 ||
      health_check_failed > 0 ||
      deploy_check_failed > 0 ||
      backup_failed > 0 ||
      deployment_readiness_failed > 0 ||
      redis_inject_failed > 0 )); then
    exit 1
fi

exit 0
