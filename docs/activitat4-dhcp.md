# DHCP central amb Terraform, Kea i Ansible (delegació 24)

Marc Sánchez Martínez · rang 10.24.0.0/16

`make deploy_dhcp` fa el desplegament complet: inicia els routers i `pve01`, prepara l'accés de Terraform, crea `dhcp01`, hi instal·la Kea i configura els relays. Si tot ja està desplegat, dona 0 canvis.

Requisits al node de control: els de l'activitat 3, Terraform 1.6 o posterior (provat amb la 1.17.3) i la llibreria Python `netaddr`.

## Peces

| Peça | On és | Què fa |
|---|---|---|
| Terraform | `infrastructure/terraform/proxmox/` | Plantilla Debian 13 i contenidor `dhcp01` (LXC 201). Detalls al seu `README.md` |
| Rol `proxmox_node` | `automation/ansible/roles/` | Usuari, rol i token de Terraform; desactiva el watchdog d'alta disponibilitat |
| Rol `kea_dhcp` | `automation/ansible/roles/` | Instal·la Kea, genera la configuració, la valida i només llavors l'activa |
| Rol `dhcp_relay` | `automation/ansible/roles/` | Relays de RouterOS i retirada del DHCP provisional de l'activitat 2 |

Les dades surten de dos llocs, sense repetir adreces a les plantilles:

- `configs/address-plan.tsv`: noms, IP i MAC. D'aquí surten les reserves.
- `automation/ansible/inventories/group_vars/all/networks.yml`: àmbits, pools i relays.

## Àmbits i relays

| Xarxa | Àmbit | Pool | Relay (router, interfície, adreça) |
|---|---|---|---|
| dmz | 10.24.0.192/27 | .210 - .222 | `vcorp-dmz`: mikrotik0, ether3, 10.24.0.193 |
| privada | 10.24.0.128/26 | .150 - .190 | `vcorp-privada`: mikrotik0, ether4, 10.24.0.129 |
| pl0 | 10.24.0.0/25 | .70 - .126 | `vcorp-planta00`: mikrotik1, ether4, 10.24.0.1 |
| pl1 | 10.24.1.0/24 | .100 - .254 | `vcorp-planta01`: mikrotik2, ether4, 10.24.1.1 |
| pl2 | 10.24.2.0/24 | .100 - .254 | `vcorp-planta02`: mikrotik2, ether5, 10.24.2.1 |
| pl3 | 10.24.3.0/25 | .70 - .126 | `vcorp-planta03`: mikrotik3, ether3, 10.24.3.1 |
| pl3_direccio | 10.24.3.128/25 | .150 - .254 | `vcorp-direccio`: mikrotik3, ether4, 10.24.3.129 |

DNS anunciat: 10.24.0.137 (`dns01`). Adreces fixes, fora del DHCP: `pve01` (.133) i `dhcp01` (.136).

Reserves: websrv .0.197, dbsrv .0.134, infosrv .0.135, expo1 .0.33 i printer0-3 a 10.24.n.65. Els expositors 2, 3 i 4 tenen l'adreça guardada al pla, però no tenen reserva perquè encara no estan desplegats i no tenen MAC.

El rol comprova abans d'aplicar res que cada reserva és dins la seva xarxa, fora del pool i sense IP ni MAC repetides.

## Proves

`make validate_dhcp` inicia els equips d'un en un, mira el lease a Kea i el que ha rebut el client, renova i atura la màquina. Amb `VMS="dbsrv printer1"` es limita a uns quants.

| Prova | Resultat |
|---|---|
| 8 equips amb reserva (websrv, dbsrv, infosrv, expo1, printer0-3) | Reben l'adreça del pla |
| 4 llocs d'usuari (plantes 1, 2, 3 i direcció) | Reben una adreça del pool de la seva xarxa |
| Màscara, passarel·la i DNS | Correctes als 12 equips |
| Renovació del lease | Conserven la mateixa adreça |
| Errors als registres de Kea | Cap |
| Segona execució de `make deploy_dhcp` | Terraform «No changes» i Ansible 0 canvis |

## Problemes trobats

1. **`pve01` es reiniciava sol.** El mòdul `softdog` de l'alta disponibilitat donava la VM per penjada quan el seu rellotge es retardava. Amb un sol node no serveix, i el rol `proxmox_node` el desactiva.
2. **Les descàrregues grans s'aturaven.** RouterOS envia paquets agrupats i la targeta `virtio` de VirtualBox 7.0 els entregava sense dividir, de manera que l'equip els descartava. Amb la targeta Intel 82540EM funciona, i és la que fan servir ara els scripts.
3. **La plantilla triga uns 20 minuts.** La llicència gratuïta de RouterOS CHR limita cada interfície a 1 Mbit/s.
4. **Dos servidors DHCP alhora.** El DHCP provisional dels routers competiria amb Kea. El rol `dhcp_relay` el retira i `make reset-routers` ja no el crea (es pot recuperar amb `ROUTER_DHCP=1`).
