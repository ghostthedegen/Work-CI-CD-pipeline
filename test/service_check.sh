#!/usr/bin/env bash

SERVICE="${1:-docker}"

if  systemctl is-active --quiet "$SERVICE"; then
    echo "$SERVICE is running"
    exit 0
else
    echo "$SERVICE is not running"
    exit 1
fi