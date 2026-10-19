#!/usr/bin/env bash

URL="https://api.github.com"

response=$(curl -s "$URL")

if echo "$response" | grep -q "current_user_url"; then
  echo "API responded successfully"

  value=$(echo "$response" | jq -r '.current_user_url')
  echo "Current user URL: $value"
else
  echo "API response did not contain the expected data"
fi