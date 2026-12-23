#!/usr/bin/env bash
# Ferma il lab.
source "$(dirname "$0")/common.sh"
docker compose down
echo "[+] Lab fermato."
