# DNS central amb BIND9, Terraform i Ansible (delegació 24)

Marc Sánchez Martínez · rang 10.24.0.0/16 · nom de la delegació: `marcsanchezfp24`

`make deploy_dns` fa el desplegament complet: routers, `pve01`, contenidors, Kea amb la reserva de `dns01`, relays i BIND9.

## `dns01`

| Concepte | Valor |
|---|---|
| Contenidor | LXC 202, Debian 13, sense privilegis, 1 CPU, 512 MB, 6 GB |
| Xarxa | `privada`, IPv4 per DHCP, sense adreça ni passarel·la estàtiques |
| MAC | 02:00:00:00:00:89, local i fixa (0x89 = 8 × 16 + 9 = 137) |
| Adreça | 10.24.0.137, per reserva de Kea |

La MAC no coincideix amb cap altra del pla: els equips de VirtualBox fan servir el prefix 08:00:27 i `dhcp01` la 02:00:00:00:00:88. El rol de Kea ho comprova a cada execució.

## Inventari generat per Terraform

`infrastructure/terraform/proxmox/inventory.tf` escriu `automation/ansible/inventories/proxmox_lxc.yml` amb `yamlencode`. Les MAC surten dels recursos de Proxmox. El fitxer no es versiona ni s'edita, i Ansible el carrega juntament amb `lab.yml`.

- `dhcp01` hi porta `vcorp_ipv4_cidr` i `ansible_host`, perquè la seva IP és estàtica.
- `dns01` no hi porta cap IP. Kea i Ansible la resolen amb `terraform_service_ip_assignments` (`group_vars/all/services.yml`).

El rol `kea_dhcp` crea les reserves de tots els hosts de `terraform_services`, a més de les dels equips de VirtualBox. Si `dns01` ha arrencat abans que existís la seva reserva, el playbook el reinicia perquè demani l'adreça bona.

## Zones

Les dades són a `automation/ansible/inventories/group_vars/all/dns.yml`. Les IP dels equips no s'hi escriuen: surten de `configs/address-plan.tsv`, la mateixa font que les reserves DHCP. Les úniques adreces escrites a mà són les dels routers.

| Zona | Registres |
|---|---|
| `marcsanchezfp24.com` | `websrv`, `www` (àlies de `websrv`), `ns1` |
| `marcsanchezfp24.lan` | `pve01`, `dhcp01`, `dns01`, `dbsrv`, `infosrv`, `websrv`, `printer0`-`printer3`, `mikrotik0`-`mikrotik3`, `ns1` i la delegació de les quatre subzones |
| `planta00.marcsanchezfp24.lan` | `printer`, `expo1`, `gw` |
| `planta01.marcsanchezfp24.lan` | `printer`, `gw` |
| `planta02.marcsanchezfp24.lan` | `printer`, `gw` |
| `planta03.marcsanchezfp24.lan` | `printer`, `gw`, `gw-direccio` |
| `24.10.in-addr.arpa` (inversa) | Un PTR per cada registre A que no sigui un àlies. Es genera sol a partir de les zones directes |

Direcció forma part de la planta 3. Els noms dels seus equips amb adreça fixa porten el sufix `-direccio`. Els llocs d'usuari no es publiquen, perquè tenen una adreça dinàmica.

Els àlies (`ptr: false`) no generen PTR, perquè cada IP en tingui un de sol: `printer.planta02` és un àlies i el PTR de 10.24.2.65 apunta a `printer2.marcsanchezfp24.lan`.

Per canviar un registre: editar `dns.yml` o el pla, augmentar `vcorp_dns_serial` i executar `make deploy_dns`.

## Decisions de seguretat

- **Qui pot consultar:** només 127.0.0.0/8 i 10.24.0.0/16 (inclou el túnel WireGuard), tant les zones com la recursió i la memòria cau. La resta rep `REFUSED`.
- **Autoritatiu i recursiu al mateix servidor:** hi ha un sol servidor, només per a clients interns i sense cap port publicat a Internet. Si un dia `marcsanchezfp24.com` s'ha de servir a l'exterior, caldria un servidor autoritatiu separat i sense recursió.
- **Transferències i actualitzacions dinàmiques:** desactivades. No hi ha cap secundari.
- **Dominis externs:** `forward only` cap a 8.8.8.8, amb validació DNSSEC.
- **Tallafoc:** `mikrotik0` no reenvia el port 53 des de l'exterior. Des de la VPN, la xarxa privada està autoritzada.
- **Permisos:** les zones són de `root:bind` amb mode 0640 en un directori 0750. BIND9 les llegeix, però no les pot modificar.
- **TTL i SOA:** TTL d'1 hora, perquè les adreces són reserves i canvien poc; 5 minuts per a les respostes negatives, perquè un nom nou es vegi aviat.
- **Recàrrega segura:** cada fitxer es valida (`named-checkzone`, `named-checkconf`) abans de substituir el que està en servei. Després es valida el conjunt amb `named-checkconf -z`, i només llavors es fa `rndc reload`.
- **Registres:** `journalctl -u named`.

## Proves

`make validate_dns` consulta totes les zones i prova la resolució des d'un client de cada segment, d'un en un.

| Prova | Resultat |
|---|---|
| SOA (amb autoritat) i NS de les 6 zones directes i de la inversa | Correcte |
| PTR de servidors, impressores, `expo1` i `mikrotik0` | Coincideixen amb els registres A |
| Registres A de servidors, impressores i `expo1` | Coincideixen amb el pla i les reserves |
| Consulta per TCP | Correcte |
| Nom intern inexistent | `NXDOMAIN` |
| `example.com` | Es resol pel reenviador |
| Transferència de zona (AXFR) | Rebutjada |
| Consulta des d'un origen fora de 10.24.0.0/16 | `REFUSED`, tant per a noms interns com externs |
| Client de cada segment (websrv, dbsrv, printer0, pc-pl1-01, pc-pl2-01, pc-pl3-01, pc-direccio-01) | Rep el DNS 10.24.0.137 i resol `dbsrv`, la impressora de la seva planta, `websrv` i un domini extern |
| Reinici de `dns01` | Conserva 10.24.0.137 i BIND9 torna a respondre |
| Aturada i arrencada de `pve01` | `dhcp01` i `dns01` arrenquen sols |
| Segona execució de `make deploy_dns` | Terraform «No changes» i Ansible 0 canvis |

Exemple de resposta:

```text
$ dig +short @10.24.0.137 printer.planta02.marcsanchezfp24.lan
10.24.2.65
```
