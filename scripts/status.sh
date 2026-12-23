#!/usr/bin/env bash
# Mostra stato container, BGP, RPKI e raggiungibilita' della vittima.
source "$(dirname "$0")/common.sh"

echo "=== Container ==="
docker compose ps

echo
echo "=== R3: BGP summary ==="
vtysh_r3 -c "show bgp summary" 2>&1 || true

echo
echo "=== R3: RPKI cache ==="
vtysh_r3 -c "show rpki cache-server" 2>&1 || true
vtysh_r3 -c "show rpki cache-connection" 2>&1 || true

echo
echo "=== R3: 203.0.113.0/24 ==="
show_prefix 203.0.113.0/24

echo
echo "=== R4: BGP summary ==="
vtysh_r4 -c "show bgp summary" 2>&1 || true

echo
echo "=== H3 -> 203.0.113.10 ==="
h3_get
echo
