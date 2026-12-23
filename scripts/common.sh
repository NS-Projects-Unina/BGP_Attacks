#!/usr/bin/env bash
# Funzioni condivise dagli script del lab.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

vtysh_r3() { docker exec bgp-r3 vtysh "$@"; }
vtysh_r4() { docker exec bgp-r4 vtysh "$@"; }

# Entra in router bgp <asn> address-family ipv4 unicast.
bgp_af() {
    local container="$1" asn="$2"
    shift 2
    docker exec "$container" vtysh \
        -c "configure terminal" \
        -c "router bgp $asn" \
        -c "address-family ipv4 unicast" \
        "$@"
}

bgp_global() {
    local container="$1" asn="$2"
    shift 2
    docker exec "$container" vtysh \
        -c "configure terminal" \
        -c "router bgp $asn" \
        "$@"
}

r3_af() { bgp_af bgp-r3 65003 "$@"; }
r3_global() { bgp_global bgp-r3 65003 "$@"; }
r4_af() { bgp_af bgp-r4 65004 "$@"; }
r4_global() { bgp_global bgp-r4 65004 "$@"; }

wait_established() {
    local tries="${1:-45}"
    local i count
    for i in $(seq 1 "$tries"); do
        # Servono entrambi i peer principali, R2 e R4.
        count=$(docker exec bgp-r3 vtysh -c "show bgp summary json" 2>/dev/null \
            | grep -c '"Established"' || true)
        if [ "${count:-0}" -ge 2 ]; then
            return 0
        fi
        sleep 2
    done
    return 1
}

wait_rpki() {
    local tries="${1:-120}"
    local i
    for i in $(seq 1 "$tries"); do
        if docker exec bgp-r3 vtysh -c "show rpki cache-connection" 2>/dev/null \
            | grep -q "(connected)"; then
            # Il VRP del lab nella prefix-table prova che il sync e' arrivato.
            # Non usare il log "rtr_mgr sync is done": FRR non lo scrive a info.
            # La tabella stampa "203.0.113.0   24 - 24   65001", senza /24.
            if docker exec bgp-r3 vtysh -c "show rpki prefix-table" 2>/dev/null \
                | grep -q "203\.0\.113\.0"; then
                # Le route ricevute prima del sync RTR vanno rivalidate.
                docker exec bgp-r3 vtysh -c "clear bgp 10.0.23.2 soft in" >/dev/null 2>&1 || true
                docker exec bgp-r3 vtysh -c "clear bgp 10.0.34.4 soft in" >/dev/null 2>&1 || true
                return 0
            fi
        fi
        sleep 2
    done
    return 1
}

r4_net_add() { r4_af -c "network $1"; }
r4_net_del() { r4_af -c "no network $1" >/dev/null 2>&1 || true; }

r3_rov_on() {
    r3_af -c "neighbor 10.0.34.4 route-map RPKI-IN in" \
          -c "neighbor 10.0.34.4 soft-reconfiguration inbound"
    docker exec bgp-r3 vtysh -c "clear bgp 10.0.34.4 soft in" >/dev/null 2>&1 || true
}

r3_rov_off() {
    r3_af -c "neighbor 10.0.34.4 route-map ALLOW-ALL in"
    docker exec bgp-r3 vtysh -c "clear bgp 10.0.34.4 soft in" >/dev/null 2>&1 || true
}

reset_scenarios() {
    local p
    for p in 203.0.113.0/25 203.0.113.0/24 198.51.100.0/24; do
        r4_net_del "$p"
    done
    r4_global -c "no neighbor 10.0.34.3 shutdown" >/dev/null 2>&1 || true
    r4_global -c "neighbor 10.0.34.13 shutdown" >/dev/null 2>&1 || true
    r3_global -c "neighbor 10.0.34.14 shutdown" >/dev/null 2>&1 || true
    r3_af -c "neighbor 10.0.34.4 route-map RPKI-IN in" >/dev/null 2>&1 || true
    r3_af -c "neighbor 10.0.34.14 route-map RPKI-IN in" >/dev/null 2>&1 || true
    docker exec bgp-r3 vtysh -c "clear bgp 10.0.34.4 soft in" >/dev/null 2>&1 || true
    docker exec bgp-r3 vtysh -c "clear bgp 10.0.34.14 soft in" >/dev/null 2>&1 || true
}

# Alza la sessione forged e annuncia il /24 vittima da R4.
forged_origin_setup() {
    r3_rov_on
    r3_global -c "no neighbor 10.0.34.14 shutdown"
    r4_global -c "neighbor 10.0.34.3 shutdown"
    r4_global -c "no neighbor 10.0.34.13 shutdown"
    r4_net_add 203.0.113.0/24
}

h3_get() {
    docker exec bgp-h3 sh -c 'curl -m 3 -s http://203.0.113.10/ || echo CURL_FAILED'
}

show_prefix() {
    local prefix="$1"
    docker exec bgp-r3 vtysh -c "show bgp ipv4 unicast $prefix" 2>&1 || true
}
