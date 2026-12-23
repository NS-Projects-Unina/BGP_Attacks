#!/usr/bin/env bash
# Esegue uno scenario S1-S6 e stampa le evidenze.
source "$(dirname "$0")/common.sh"

usage() {
    cat <<'EOF'
Uso: ./scripts/scenario.sh <scenario>

  baseline       S1: R4 non annuncia nulla, H3 raggiunge LEGIT
  hijack         S2: R4 annuncia 203.0.113.0/25, ROV disattivato -> ROGUE
  rov-on         S3: prepara il /25, poi applica RPKI-IN -> invalido scartato
  rov-off        R3 torna a ALLOW-ALL (per dimostrare l'attacco)
  notfound       S4: R4 annuncia 198.51.100.0/24 (nessuna ROA) -> accettato
  maxlength      S6: R4 annuncia 203.0.113.0/24 con origin 65004 -> invalido
  forged-origin  S5: sessione con local-as 65001 -> RPKI valido, H3 va su ROGUE
  forged-filter  S5b: prepara il forged-origin, poi applica il filtro
  reset          Ripristina lo stato iniziale
EOF
}

case "${1:-}" in
    baseline)
        reset_scenarios
        r3_rov_on
        sleep 4
        echo "[S1] Baseline: R4 non annuncia il prefisso vittima."
        h3_get
        echo
        show_prefix 203.0.113.0/24
        ;;
    hijack)
        reset_scenarios
        r3_rov_off
        r4_net_add 203.0.113.0/25
        sleep 5
        echo "[S2] R4 annuncia 203.0.113.0/25, ROV spento su R3."
        h3_get
        echo
        show_prefix 203.0.113.0/25
        ;;
    rov-on)
        reset_scenarios
        r3_rov_off
        r4_net_add 203.0.113.0/25
        sleep 5
        echo "[S3] Hijack /25 attivo, ROV spento su R3:"
        h3_get
        echo
        r3_rov_on
        sleep 5
        echo "[S3] ROV attivo: il /25 invalido deve sparire dalla RIB di R3."
        h3_get
        echo
        show_prefix 203.0.113.0/24
        show_prefix 203.0.113.0/25
        ;;
    rov-off)
        r3_rov_off
        sleep 3
        echo "[*] ROV disattivato su R3 (ALLOW-ALL)."
        ;;
    notfound)
        reset_scenarios
        r3_rov_on
        r4_net_add 198.51.100.0/24
        sleep 5
        echo "[S4] R4 annuncia 198.51.100.0/24: nessuna ROA -> NotFound, accettato."
        show_prefix 198.51.100.0/24
        ;;
    maxlength)
        reset_scenarios
        r3_rov_on
        r4_net_add 203.0.113.0/24
        sleep 5
        echo "[S6] R4 annuncia lo stesso /24 con origin 65004: invalido."
        h3_get
        echo
        show_prefix 203.0.113.0/24
        ;;
    forged-origin)
        reset_scenarios
        forged_origin_setup
        sleep 6
        echo "[S5] Sessione forged-origin (local-as 65001), RPKI vede origin valido."
        h3_get
        echo
        show_prefix 203.0.113.0/24
        ;;
    forged-filter)
        reset_scenarios
        forged_origin_setup
        sleep 5
        echo "[S5b] Forged-origin attivo, H3 deve vedere ROGUE:"
        h3_get
        echo
        r3_af -c "neighbor 10.0.34.14 route-map FORGED-IN in"
        docker exec bgp-r3 vtysh -c "clear bgp 10.0.34.14 soft in" >/dev/null 2>&1 || true
        sleep 5
        echo "[S5b] Filtro prefix-list applicato al peer forged: deve essere scartato."
        h3_get
        echo
        show_prefix 203.0.113.0/24
        ;;
    reset)
        reset_scenarios
        echo "[+] Scenari azzerati."
        ;;
    *)
        usage
        exit 1
        ;;
esac
