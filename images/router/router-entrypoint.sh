#!/bin/sh
set -e

if [ -n "${SECONDARY_IP:-}" ]; then
    ip addr add "$SECONDARY_IP" dev "${SECONDARY_IFACE:-eth0}" 2>/dev/null || true
fi

# Docker Desktop espone /proc/sys in sola lettura; il valore è già 1.
# Su host Linux normali questo lo imposta esplicitamente.
sysctl -w net.ipv4.ip_forward=1 2>/dev/null || true

if [ "$(cat /proc/sys/net/ipv4/ip_forward)" != "1" ]; then
    echo "WARN: net.ipv4.ip_forward is not 1; forwarding may fail." >&2
fi

exec /sbin/tini -- "$@"
