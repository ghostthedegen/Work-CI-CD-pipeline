#!/usr/bin/env bash

set -euo pipefail

ROLE="${1:-}"

ROLES=(
  docker_install
  redis
  rabbitmq
  uptime_kuma
  nginx
  fail2ban
)

if [[ -z "$ROLE" ]]; then
  echo "usage: $0 <role>"
  exit 1
fi

if ! command -v molecule >/dev/null 2>&1; then
  echo "error: Molecule is not installed"
  exit 1
fi

run_test() {
  local role="$1"
  local role_dir="roles/$role"
  local molecule_dir="$role_dir/molecule/default"

  if [[ ! -d "$role_dir" ]]; then
    echo "Role doesn't exist: $role"
    exit 1
  fi

  if [[ ! -d "$molecule_dir" ]]; then
    echo "Molecule doesn't exist: $role"
    exit 1
  fi

  echo "Testing role: $role"

(
  cd "$role_dir"
  molecule test
)

  echo "Tests passed: $role"
}

if [[ "$ROLE" == "all" ]]; then
  for role in "${ROLES[@]}"; do
    run_test "$role"
  done
else
  run_test "$ROLE"
fi

