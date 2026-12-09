# Guia ràpida d'operació i examen (delegació 24)

Tot s'executa des de `~/VirtualCorp-student` si no es diu el contrari.

## 0. Abans de començar (30 minuts abans)

```bash
make start_lab                     # routers -> pve01 -> comprova Kea i BIND9 -> clients de prova
sudo wg-quick up ~/VirtualCorp-student/artifacts/vpn/vcorp-sysadmin.conf
ping -c2 10.24.10.1                # mikrotik0 pel túnel
make validate_dns VMS=websrv       # zones, inversa i un client
```

En acabar: `sudo wg-quick down ...` i `make stop_lab`.

## 1. Adreces clau

| Equip | IP | Com hi entro |
|---|---|---|
| mikrotik0 | 127.0.0.1:2200 (fora) / 10.24.0.225 / 10.24.10.1 (VPN) | `ssh -i ~/.ssh/vcorp_sysadmin -p 2200 sysadmin@127.0.0.1` |
| mikrotik1 / 2 / 3 | 10.24.0.226 / .230 / .234 | VPN: `ssh -i ~/.ssh/vcorp_sysadmin sysadmin@10.24.0.226` |
| pve01 | 10.24.0.133 | `ssh -i ~/.ssh/vcorp_sysadmin root@10.24.0.133` · web https://10.24.0.133:8006 |
| dhcp01 (LXC 201) | 10.24.0.136 (fixa) | `ssh -i ~/.ssh/vcorp_sysadmin root@10.24.0.136` |
| dns01 (LXC 202) | 10.24.0.137 (reserva) | `ssh -i ~/.ssh/vcorp_sysadmin root@10.24.0.137` |
| websrv / dbsrv / infosrv | .0.197 / .0.134 / .0.135 | `ssh -i ~/.ssh/vcorp_sysadmin sysadmin@10.24.0.134` |
| printerN | 10.24.N.65 | igual, usuari `sysadmin` |

Sense VPN, saltant per mikrotik0: primer `ssh-add ~/.ssh/vcorp_sysadmin` (el salt `-J` no fa servir el `-i`) i després `ssh -J sysadmin@127.0.0.1:2200 sysadmin@10.24.0.134`.

Amb `ssh-add` fet, es pot ometre `-i` a tots els exemples.

### SSH amb i sense contrasenya

- **Sense contrasenya (clau):** tots els exemples de dalt. El professor entra amb `vcorp_auditor` com a usuari `auditor` als routers, `sysadmin` als Debian i `root` a Proxmox i als LXC.
- **Amb contrasenya:**
  - Routers: `ssh -o PubkeyAuthentication=no -p 2200 sysadmin@127.0.0.1`. La contrasenya és la de `infrastructure/bash/router_base.sh`.
  - Proxmox: `ssh -o PubkeyAuthentication=no root@10.24.0.133`. La contrasenya és a `.secrets/pve_root_password`, fora de Git.
- Els Debian no tenen contrasenya: `sysadmin` només entra amb clau i `root` està bloquejat. Per demostrar-ho: `ssh -o PubkeyAuthentication=no sysadmin@10.24.0.134` dona `Permission denied (publickey,password)`. És una decisió de seguretat de l'activitat 2.

## 2. On és cada cosa

| Vull canviar… | Fitxer | Aplicar amb |
|---|---|---|
| IP o MAC d'un equip, reserva DHCP | `configs/address-plan.tsv` | `make deploy_dhcp` (i `make deploy_dns`) |
| Pools, passarel·les, relays | `automation/ansible/inventories/group_vars/all/networks.yml` | `make deploy_dhcp` |
| Registres DNS | `automation/ansible/inventories/group_vars/all/dns.yml` (+ pujar `vcorp_dns_serial`) | `make deploy_dns` |
| Contenidors (RAM, CPU, disc) | `infrastructure/terraform/proxmox/variables.tf` | `make terraform_plan` i `make terraform_apply` |
| VPN (xarxes, clients, port) | `automation/ansible/inventories/group_vars/all/vpn.yml` | `make configure_vpn` |
| Equips de VirtualBox | `infrastructure/bash/equipment.conf.sh` + pla | `make deploy_equipment` |
| Versions de les ISO | `infrastructure/bash/versions.sh` | `make create_templates` |
| Adreces dels routers | `infrastructure/bash/deploy_routers.sh` | `make reset-routers` |

## 3. Comprovacions ràpides

```bash
# DHCP
ssh root@10.24.0.136 'systemctl status kea-dhcp4-server --no-pager | head -3'
ssh root@10.24.0.136 'tail -5 /var/lib/kea/kea-leases4.csv'      # leases (IP, MAC, ...)
ssh root@10.24.0.136 'journalctl -u kea-dhcp4-server -n 20'      # DHCP4_LEASE_ALLOC
ssh -p 2200 sysadmin@127.0.0.1 '/ip dhcp-relay print detail'     # relays (a cada router)

# DNS (zona directa i inversa)
dig @10.24.0.137 dbsrv.marcsanchezfp24.lan
dig @10.24.0.137 printer.planta02.marcsanchezfp24.lan +short
dig @10.24.0.137 websrv.marcsanchezfp24.com +short
dig @10.24.0.137 -x 10.24.0.134 +short                           # inversa -> dbsrv
dig @10.24.0.137 marcsanchezfp24.lan SOA
dig @10.24.0.137 example.com +short                              # extern pel reenviador

# VPN
ssh -p 2200 sysadmin@127.0.0.1 '/interface wireguard peers print detail'   # last-handshake
sudo wg show

# Terraform (no ha de proposar canvis)
make terraform_plan

# Tot de cop
make validate_equipment
make validate_dhcp VMS="dbsrv printer1"
make validate_dns VMS="pc-pl1-01"
```

Des d'un client: `ip a`, `ip r` (passarel·la), `cat /etc/resolv.conf` (DNS 10.24.0.137), `getent hosts printer.planta01.marcsanchezfp24.lan`.

## 4. Modificacions típiques en directe

`make dhcp_dns` (uns 50 s) aplica Kea i BIND9 sense Terraform ni routers. Fes-lo servir per canviar IP, reserves, pools o registres. `make deploy_dhcp` i `make deploy_dns` fan el desplegament complet (uns 3 minuts).

Perquè un client agafi la configuració nova sense reiniciar: `ssh sysadmin@<IP antiga> 'sudo dhcpcd -n enp0s3'`. La sessió es talla, perquè la IP canvia.

### Canviar la IP d'un equip amb reserva (exemple: printer1 de .65 a .66)
1. A `configs/address-plan.tsv`, canviar `10.24.1.65` per `10.24.1.66` a la línia de `printer1`. Ha de ser fora del pool (pl1: .100-.254).
2. A `dns.yml`, pujar `vcorp_dns_serial`. Els registres A i PTR agafen la IP del pla i no cal tocar-los.
3. `make dhcp_dns`
4. `ssh sysadmin@10.24.1.65 'sudo dhcpcd -n enp0s3'`
5. Comprovar: `ssh sysadmin@10.24.1.66 hostname`, `dig @10.24.0.137 printer.planta01.marcsanchezfp24.lan +short` i `dig @10.24.0.137 -x 10.24.1.66 +short`.

Provat: funciona tal qual.

### Canviar la IP d'un router en una LAN (exemple: mikrotik2 a la planta 1, de .1 a .2)
La IP del router és la passarel·la dels clients, l'adreça del relay i un registre DNS. Es fa sense tall: primer s'afegeix la nova, es migren els clients i després es treu la vella.

1. Fitxers:
   - `networks.yml`, xarxa `pl1`: `gateway: 10.24.1.2`. D'aquí surten l'opció de passarel·la de Kea i el `local-address` del relay.
   - `dns.yml`: `{name: gw, ip: 10.24.1.2}` a `planta01` i pujar el serial.
   - `infrastructure/bash/deploy_routers.sh`: a `mikrotik2`, `"10.24.1.2/24"`, perquè un `make reset-routers` ho mantingui.
2. Router, afegint la nova sense treure la vella:
   `ssh sysadmin@10.24.0.230 '/ip address add address=10.24.1.2/24 interface=ether4'`
3. `cd automation/ansible && ansible-playbook playbooks/configure_dhcp_dns.yml --limit dhcp01,dns01,mikrotik2` (uns 55 s; actualitza Kea, BIND9 i el relay).
4. Clients de la planta: `ssh sysadmin@<IP> 'sudo dhcpcd -n enp0s3'` i comprovar amb `ip r` que la passarel·la és `10.24.1.2`.
5. Treure la vella: `ssh sysadmin@10.24.0.230 '/ip address remove [find address="10.24.1.1/24"]'`
6. Comprovar: `/ip address print`, `/ip dhcp-relay print`, `ping 1.1.1.1` des d'un client i `dig @10.24.0.137 -x 10.24.1.2 +short`.

Provat: funciona tal qual. RIP no s'ha de tocar perquè la xarxa (10.24.1.0/24) no canvia.

Si l'IP és d'un enllaç entre routers (`rt*`), a més cal canviar la ruta per defecte del router veí (`/ip route set [find dst-address=0.0.0.0/0] gateway=...`), l'`ansible_host` del router a `inventories/lab.yml`, `ROUTER_MGMT_IPS` al `Makefile` i el registre `mikrotikN` a `dns.yml`.

### Afegir una reserva DHCP a un equip nou
1. Afegir una línia a `configs/address-plan.tsv`: `nom<TAB>xarxa<TAB>IP<TAB>MAC<TAB>reserva<TAB>descripció`. La IP ha de ser de la xarxa i **fora del pool**; el rol ho comprova.
2. `make dhcp_dns`.
3. Per publicar-lo al DNS: afegir `{name: nom, host: nom}` a la zona que toqui de `dns.yml`, pujar el serial i fer `make dhcp_dns`. El PTR surt sol.

### Canviar el pool d'una xarxa
Editar `pool:` a `networks.yml` i fer `make dhcp_dns`. Kea es valida (`kea-dhcp4 -t`) abans de reiniciar-se.

### Afegir o canviar un registre DNS
Editar `dns.yml`, pujar `vcorp_dns_serial` (AAAAMMDDnn) i fer `make dhcp_dns`. Les zones es validen amb `named-checkzone` abans de substituir-les i es recarreguen amb `rndc reload`.

### Canviar la RAM d'un contenidor
`variables.tf` → `memory_mb`, després `make terraform_plan`. Ha de dir `1 to change` i no `replace`. Després `make terraform_apply`.

### Canviar la RAM o la xarxa d'una VM de VirtualBox
- Equip nou: `equipment.conf.sh`.
- Equip existent (apagat): `VBoxManage modifyvm dbsrv --memory 1024` o `--intnet1 pl1`.

### Afegir un client VPN
Afegir `- {name: nou, address: 10.24.10.3}` a `vpn_clients` (`vpn.yml`) i fer `make configure_vpn`. El fitxer queda a `artifacts/vpn/vcorp-nou.conf`.

## 5. Com funcionen els scripts Bash (resum)

- **`deploy_routers.sh` → `router_base.sh`:** per a cada router crea la VM, clona el disc CHR i arrenca amb NIC1 en NAT i un port SSH local (2200-2203). Hi crea l'usuari `sysadmin` amb la clau i l'`auditor`. Genera un `.rsc` (IP, RIP, NAT a mikrotik0, `ssh forwarding`), el puja amb `scp`, l'importa i l'apaga. Als routers 1-3, NIC1 passa a la xarxa interna. Només `mikrotik0` es queda el NAT.
- **`create_templates.sh`:** baixa la ISO i comprova el sha256. Amb `xorriso`, posa a l'`initrd` el `preseed.cfg`, les claus i el servei `vcorp-firstboot`, i fa que `isolinux` arrenqui sol. Instal·la desatès amb NAT (només aquí). Quan s'apaga, treu la NIC i el DVD i fa el snapshot `base`.
- **`deploy_equipment.sh`:** per a cada línia d'`equipment.conf.sh` fa `clonevm --snapshot base --options link` (clon enllaçat), amb una sola NIC `intnet` i la MAC del pla. Posa el nom al número de sèrie DMI, que el servei de primera arrencada fa servir de *hostname*. Després crida `deploy_pve01.sh`.
- **`deploy_pve01.sh`:** genera l'`answer.toml` (IP .133, claus, contrasenya a `.secrets/`) i el valida. Fa la ISO desatesa amb `proxmox-auto-install-assistant prepare-iso` i crea la VM amb `--nested-hw-virt on`.
- **`common.sh`:** funcions `log_info/ok/warn/err` i `wait_ssh`. **`versions.sh`:** versions, URL i sumes fixes.

## 6. Problemes coneguts

| Símptoma | Causa i solució |
|---|---|
| Un client no rep IP | Routers o `pve01` apagats. Fer `make start_lab` i mirar els relays i el lease. |
| Ansible: `Host key verification failed` | Routers recreats. Fer `make trust_routers`. |
| Contenidor recreat i SSH falla | `ssh-keygen -R 10.24.0.136` |
| Descàrregues lentes | Llicència gratuïta de CHR: 1 Mbit/s per interfície. És normal. |
| `pve01` es reiniciava | Watchdog de l'alta disponibilitat. Desactivat pel rol `proxmox_node`. |
| VirtualBox no arrenca | Cal el kernel 6.14 (GRUB ja el té per defecte); amb el 7.0 VirtualBox 7.0.16 no compila. |
