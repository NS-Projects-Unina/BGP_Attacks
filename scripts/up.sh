#!/usr/bin/env bash
# Avvia il lab e attende le sessioni BGP.
source "$(dirname "$0")/common.sh"

fail=0

echo "[*] Avvio lab"
docker compose up -d --build

echo "[*] Attendo le sessioni BGP (max 90s)..."
if wait_established 45; then
    echo "[+] Sessioni BGP Established"
else
    echo "[!] Nessuna sessione Established: controlla 'docker compose logs'"
    fail=1
fi

echo "[*] Attendo la cache RPKI e rivalido le route..."
if wait_rpki 120; then
    echo "[+] Cache RPKI connessa"
else
    echo "[!] Cache RPKI non connessa: controlla 'docker logs bgp-r3' e il feed RTR."
    fail=1
fi

sleep 3
docker compose ps
echo "[i] GoRTR serve la ROA 203.0.113.0/24 AS65001 su 10.0.100.2:3323."
exit "$fail"
