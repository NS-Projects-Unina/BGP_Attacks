#!/bin/sh
set -e

: "${HOST_IP:?HOST_IP is required}"
: "${GATEWAY:?GATEWAY is required}"

ip addr add "$HOST_IP" dev eth0 2>/dev/null || true
ip route replace default via "$GATEWAY"

exec sleep infinity
