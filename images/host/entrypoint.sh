#!/bin/sh
set -e

: "${HOST_IP:?HOST_IP is required}"
: "${GATEWAY:?GATEWAY is required}"

ip addr add "$HOST_IP" dev eth0 2>/dev/null || true

if [ -n "${SECONDARY_IP:-}" ]; then
    ip addr add "$SECONDARY_IP" dev eth0 2>/dev/null || true
fi

ip route replace default via "$GATEWAY"

mkdir -p /www
printf '%s\n' "${BODY:-HOST}" > /www/index.html

exec httpd -f -p 80 -h /www
