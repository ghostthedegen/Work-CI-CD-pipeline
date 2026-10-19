#!/usr/bin/env bash

FILE="services.txt"

if grep -q "redis" "$FILE"; then
  echo "Redis exists in the file"
else
  echo "Redis does not exist in the file"
fi