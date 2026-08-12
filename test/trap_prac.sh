#!/usr/bin/env bash

cleanup() {
  echo
  echo "Cleaning up before exit..."
}

trap cleanup EXIT

echo "Script is running..."
sleep 10
echo "Script finished"