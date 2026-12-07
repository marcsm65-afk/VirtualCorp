#!/usr/bin/env bash
# Inventari d'equips de la delegacio 24 (sense pve01, que te el seu script).
# Format:  nom|tipus|xarxa interna|RAM MB|CPUs
#   tipus: server | printer (plantilla server)  /  desktop (plantilla desktop)
# Xarxes valides: dmz privada pl0 pl1 pl2 pl3 pl3_direccio
# Noms segons docs/statement.html. Les adreces i les MAC son a configs/address-plan.tsv.
# RAM ajustada perque tot (equips + pve01 + routers, ~11 GB) hi capiga en un host de 16 GB.

EQUIPMENT=(
  # DMZ
  "websrv|server|dmz|512|1"
  # Zona privada
  "dbsrv|server|privada|512|1"
  "infosrv|server|privada|512|1"
  # Impressores (una per planta)
  "printer0|printer|pl0|256|1"
  "printer1|printer|pl1|256|1"
  "printer2|printer|pl2|256|1"
  "printer3|printer|pl3|256|1"
  # Expositor i llocs d'usuari (LXQt)
  "expo1|desktop|pl0|768|2"
  "pc-pl1-01|desktop|pl1|768|2"
  "pc-pl2-01|desktop|pl2|768|2"
  "pc-pl3-01|desktop|pl3|768|2"
  "pc-direccio-01|desktop|pl3_direccio|768|2"
)

# Xarxes internes permeses (noms exactes de l'enunciat)
VALID_INTNETS="dmz privada pl0 pl1 pl2 pl3 pl3_direccio rt0_1 rt1_2 rt2_3"
