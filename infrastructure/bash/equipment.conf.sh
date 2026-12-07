#!/usr/bin/env bash
# Inventari d'equips de la delegacio 24 (sense pve01, que te el seu script).
# Format:  nom|tipus|xarxa interna|RAM MB|CPUs
#   tipus: server | printer (plantilla server)  /  desktop (plantilla desktop)
# Xarxes valides: dmz privada pl0 pl1 pl2 pl3 pl3_direccio
# IMPORTANT: ajusta aquesta llista a l'enunciat de la teva delegacio.
# RAM ajustada perque tot (equips + pve01 + routers, ~11 GB) hi capiga en un host de 16 GB.

EQUIPMENT=(
  # DMZ
  "web01|server|dmz|512|1"
  "dns01|server|dmz|512|1"
  # Zona privada
  "srv-fitxers01|server|privada|512|1"
  "srv-bd01|server|privada|512|1"
  # Impressores (una per planta)
  "prn-pl0|printer|pl0|256|1"
  "prn-pl1|printer|pl1|256|1"
  "prn-pl2|printer|pl2|256|1"
  "prn-pl3|printer|pl3|256|1"
  # Escriptoris (LXQt)
  "pc-pl0-01|desktop|pl0|768|2"
  "pc-pl1-01|desktop|pl1|768|2"
  "pc-pl2-01|desktop|pl2|768|2"
  "pc-pl3-01|desktop|pl3|768|2"
  "pc-direccio-01|desktop|pl3_direccio|768|2"
)

# Xarxes internes permeses (noms exactes de l'enunciat)
VALID_INTNETS="dmz privada pl0 pl1 pl2 pl3 pl3_direccio rt0_1 rt1_2 rt2_3"
