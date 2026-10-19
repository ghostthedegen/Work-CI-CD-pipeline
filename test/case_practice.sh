#!/usr/bin/env bash

ACTION="${1:-status}"

case "$ACTION" in
  start)
    echo "starting service"
    ;;

  stop)
    echo "stopping service"
    ;;

  restart)
    echo "restarting service"
    ;;

  status)
    echo "checking service"
    ;;

  *)
    echo "unknown action"
    ;;
esac

TEST_TIMEOUT="$1"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --TEST_TIMEOUT)
      shift
      ROLE="$1"
      shift
      ;;

    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

echo "Timeout selected: $TEST_TIMEOUT"