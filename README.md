# BGP hijacking e RPKI

Laboratorio di Network Security per studiare BGP hijacking e RPKI in un ambiente Docker isolato.
Quattro sistemi autonomi (AS65001, AS65002, AS65003, AS65004) sono collegati in linea con router FRR.
Il client H3 raggiunge il sito vittima `203.0.113.10` in AS65001.
Il router R4 prova a deviare il traffico con annunci BGP falsi.
Il router di confine R3 controlla le rotte con RPKI e scarta quelle non valide.

Progetto per il corso di Network Security dell'Università degli Studi di Napoli Federico II, Prof. Simon Pietro Romano.

## Topologia

```
H1 -------------- R1 -------------- R2 -------------- R3 -------------- R4 -------------- H4
203.0.113.10/24   AS65001           AS65002           AS65003           AS65004           203.0.113.10/32
(LEGIT)                                                |     |                             (ROGUE)
                                                       |     +-- rtr-static (GoRTR, ROA del lab)
                                                       +-------- H3 (client)
```

| Nodo | Ruolo | AS | IP |
|---|---|---|---|
| R1 | router di origine | 65001 | 10.0.12.1, 10.0.1.1 |
| R2 | router di transito | 65002 | 10.0.12.2, 10.0.23.2 |
| R3 | router di confine con RPKI | 65003 | 10.0.23.3, 10.0.34.3, 10.0.33.3, 10.0.100.3 |
| R4 | router attaccante | 65004 | 10.0.34.4, 10.0.4.4 |
| H1 | sito vittima | 65001 | 10.0.1.10, 203.0.113.10/24 |
| H3 | client | 65003 | 10.0.33.10 |
| H4 | sito falso | 65004 | 10.0.4.10, 203.0.113.10/32 |
| rtr-static | feed RPKI-RTR (GoRTR) | - | 10.0.100.2 |

| Rete | Subnet | Nodi |
|---|---|---|
| net12 | 10.0.12.0/24 | R1, R2 |
| net23 | 10.0.23.0/24 | R2, R3 |
| net34 | 10.0.34.0/24 | R3, R4 |
| net1h | 10.0.1.0/24 | R1, H1 |
| net3h | 10.0.33.0/24 | R3, H3 |
| net4h | 10.0.4.0/24 | R4, H4 |
| netMgmt | 10.0.100.0/24 | R3, rtr-static |

I gateway Docker sono impostati a `.254` perché `.1` è usato dai router.
R3 ha l'indirizzo secondario `10.0.34.13` e R4 ha `10.0.34.14` sulla rete net34.
La seconda sessione eBGP tra questi indirizzi serve allo scenario forged-origin.

## RPKI

- La ROA del laboratorio è in `rtr/vrps.json`: prefisso `203.0.113.0/24`, origin AS65001, maxLength 24.
- `rtr-static` esegue GoRTR e serve la ROA a R3 su `10.0.100.2:3323`.
- R3 applica il route-map `RPKI-IN`: scarta le rotte `invalid` e accetta `valid` e `notfound`.
- R1 origina `203.0.113.0/24` e R4 genera gli annunci degli scenari.
- Il feed contiene solo la ROA del laboratorio, quindi l'avvio è immediato.
  Non è un validatore completo: non scarica la tabella globale dei VRP.

## Prerequisiti

- Docker Engine o Docker Desktop con Docker Compose v2
- Git Bash su Windows o una shell POSIX
- circa 4 GB di RAM liberi

## Avvio

Dalla directory del progetto:

```bash
./scripts/up.sh
./scripts/status.sh
```

`up.sh` esegue `docker compose up -d --build`, attende le sessioni BGP e la connessione RPKI, poi mostra lo stato.
`status.sh` mostra container, sessioni BGP, feed RTR, dettaglio di `203.0.113.0/24` e risposta HTTP da H3.

Per fermare il laboratorio:

```bash
./scripts/down.sh
```

## Scenari

Ogni scenario si esegue con `./scripts/scenario.sh <nome>`.
Lo script riporta lo stato iniziale e poi applica l'annuncio o la modifica su R3 e R4.

| Scenario | Comando | Annuncio di R4 | ROV su R3 | Esito |
|---|---|---|---|---|
| S1 baseline | `baseline` | nessuno | attivo | H3 vede LEGIT |
| S2 hijack | `hijack` | `203.0.113.0/25` | disattivo | H3 vede ROGUE |
| S3 ROV | `rov-on` | `203.0.113.0/25` | attivo dopo l'attacco | il /25 invalido viene scartato, H3 torna LEGIT |
| S4 notfound | `notfound` | `198.51.100.0/24` | attivo | la rotta senza ROA viene accettata come notfound |
| S6 maxLength | `maxlength` | `203.0.113.0/24` con origin 65004 | attivo | la rotta invalida viene scartata |
| S5 forged-origin | `forged-origin` | `203.0.113.0/24` con local-as 65001 | attivo | RPKI la considera valida, H3 vede ROGUE |
| S5b forged + filtro | `forged-filter` | come S5 | attivo | il filtro FORGED-IN scarta il prefisso, H3 torna LEGIT |

Per ripristinare lo stato iniziale:

```bash
./scripts/scenario.sh reset
```

Lo scenario `rov-off` disattiva ROV su R3 e serve per mostrare l'attacco al passaggio S2.
S5 e S5b mostrano il limite di RPKI: la validazione copre l'origin ma non l'AS path.
Il filtro `FORGED-IN` in S5b è una mitigazione BGP separata da RPKI.

## Struttura

```
.
├── docker-compose.yml      # 4 router, 3 host, rtr-static
├── configs/r1..r4/         # frr.conf, daemons, vtysh.conf
├── images/router/          # FRR 10.7.1 + entrypoint
├── images/host/            # Alpine + httpd LEGIT/ROGUE
├── images/client/          # Alpine + curl, tcpdump, traceroute
├── rtr/vrps.json           # ROA servita da GoRTR
├── scripts/                # up, down, status, scenario e funzioni comuni
└── README.md
```

## Stato

Questa è la versione base del laboratorio: topologia, scenari e script da terminale.
Le versioni successive aggiungono la console web, la raccolta delle misure e la versione per DSP.

## Limiti

- Il feed RTR è statico e contiene solo la ROA del laboratorio.
- RPKI valida l'origin, non l'AS path: lo scenario S5 lo mostra.
- Gli annunci di R4 sono configurazioni FRR locali, non un attacco su rete reale.
- Il laboratorio è stato verificato su Windows 11 con Docker Desktop 27.2.0 e Docker Compose v2.

## Uso didattico

Gli indirizzi `203.0.113.0/24` e `198.51.100.0/24` sono riservati ai test dalla RFC 5737.
Il laboratorio gira su reti Docker isolate e serve solo per attività didattiche.
