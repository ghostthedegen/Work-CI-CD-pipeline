#!/usr/bin/env bash

echo "Before shift:"
echo "\$1 = $1"
echo "\$2 = $2"

shift

echo "After shift:"
echo "\$1 = $1"
echo "\$2 = ${2:-nothing}"