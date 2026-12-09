# Activitat 2 - Plantilles i equips (delegació 24)

Marc Sánchez Martínez · rang 10.24.0.0/16

## Què he fet
Aquesta activitat afegeix els equips (servidors, impressores i escriptoris) damunt dels 4 routers de l'activitat 1. Tot es fa amb `make`, sense tocar res a mà:

| Comanda | Què fa |
|---|---|
| `make create_templates` | Crea dues plantilles Debian 13.7.0 desateses (server i desktop amb LXQt + Falkon) |
| `make deploy_equipment` | Clona les plantilles (linked clones) i desplega `pve01` amb Proxmox VE 9.2-1 |
| `make validate_equipment` | Comprova VMs, xarxes internes i que no hi hagi NAT |
| `make delete_equipment` / `make delete_templates` | Esborra equips / plantilles |

## Versions fixes
Estan a `infrastructure/bash/versions.sh` i no es busca mai la darrera versió.

| Imatge | URL | sha256 (oficial) |
|---|---|---|
| `debian-13.7.0-amd64-netinst.iso` | `https://cdimage.debian.org/cdimage/archive/13.7.0/amd64/iso-cd/` | `a7ef94ac…6167e355` |
| `proxmox-ve_9.2-1.iso` | `https://download.proxmox.com/iso/` | `4e88fe41…7d4a7` |

- **Sumes:** les sumes completes són a `versions.sh`, copiades dels fitxers `SHA256SUMS` oficials. Si la descàrrega no coincideix, el desplegament s'atura.
- **URL de Debian:** l'enunciat dona `debian-cd/13.7.0/...`, que des de la sortida de la 13.8.0 retorna 404, perquè Debian mou les versions antigues a l'arxiu. S'ha canviat conscientment a l'arxiu oficial, amb la mateixa versió i la mateixa suma.
- **Actualitzacions:** per canviar una versió es crea una branca, es canvien les variables i la suma, es prova `make create_templates` i `make deploy_equipment`, i només llavors es fusiona a `main`.

RAM: per caber en un host de 16 GB, els servidors tenen 512 MB, les impressores 256 MB, els escriptoris 768 MB i pve01 3 GB (es canvia a `equipment.conf.sh` i amb `PVE_RAM_MB`).

## Com funcionen les plantilles
1. Es descarrega l'ISO netinst i es "remasteritza" amb `xorriso`: li afegeixo a l'initrd el `preseed.cfg`, les claus públiques i un servei de primer arrencada, i canvio `isolinux.cfg` perquè arrenqui sol amb el preseed.
2. La plantilla s'instal·la sola. **Només durant la instal·lació** té NAT (per baixar paquets); quan acaba l'apago, li trec la targeta de xarxa i faig un snapshot `base`.
3. Usuari `sysadmin` sense contrasenya (root bloquejat), amb `sudo` i amb les claus del professor (`vcorp_auditor.pub`) i la meva (`vcorp_sysadmin.pub`) a `authorized_keys`. No hi ha cap clau privada al repo.

## Equips

| Equip | Plantilla | Xarxa | IP (DHCP) | S'encén en desplegar |
|---|---|---|---|---|
| websrv | server | dmz | reserva 10.24.0.197 | sí |
| dbsrv, infosrv | server | privada | reserves .134 i .135 | sí |
| printer0-3 | server | pl0-pl3 | reserves 10.24.n.65 | sí |
| expo1 | desktop | pl0 | reserva .33 | sí |
| expo2-4 | desktop | pl0 | reserves .34-.36 | no (RAM) |
| conserge1-2 | desktop | pl0 | pool | no (RAM) |
| pc-pl1-01, pc-pl2-01, pc-pl3-01 | desktop | pl1, pl2, pl3 | pool | sí |
| pc-direccio-01 | desktop | pl3_direccio | pool | sí |
| pve01 | ISO de Proxmox | privada | estàtica 10.24.0.133 | sí |

Les MAC són fixes al pla (`configs/address-plan.tsv`), de manera que les reserves DHCP sobreviuen a un redesplegament. La consergeria són llocs Windows a l'enunciat; aquí són clons Debian.

## Clons
Cada equip és un *linked clone* del snapshot `base`, amb una sola targeta en la xarxa interna que toca i **DHCP**. Com que no hi ha guest additions, el nom de cada màquina es passa pel número de sèrie DMI (`setextradata`) i el servei `vcorp-firstboot` el fa servir de hostname i regenera les claus SSH del host i el machine-id.

Llista d'equips a `infrastructure/bash/equipment.conf.sh`. Els noms i les adreces segueixen `docs/statement.html`; el pla complet (IP i MAC) és a `configs/address-plan.tsv`, i `deploy_equipment` fixa a cada VM la MAC del pla.

## pve01
Proxmox s'instal·la sol amb un `answer.toml` (generat per `deploy_pve01.sh`) i `proxmox-auto-install-assistant prepare-iso`. És l'únic equip amb IP **estàtica**: 10.24.0.133/26 a la xarxa `privada` (gateway 10.24.0.129). Té la virtualització niuada activada (`--nested-hw-virt on`). Les claus SSH de root són les mateixes dues. La contrasenya de root es genera i es guarda a `.secrets/` (que està al `.gitignore`).

## Xarxes internes
Noms exactes: `dmz`, `privada`, `pl0`, `pl1`, `pl2`, `pl3`, `pl3_direccio`, `rt0_1`, `rt1_2`, `rt2_3`. Només router0 té NAT.

## Recursos de pve01
2 vCPU, 3 GB de RAM i 60 GB de disc, amb `--nested-hw-virt on` i emmagatzematge ext4 amb LVM-thin. L'enunciat proposa 4 vCPU i 8 GB, però l'amfitrió té 15 GB i ha d'executar també els routers i els equips. L'enunciat demana ajustar-ho a la capacitat de l'equip físic.

Comprovació de la virtualització imbricada des de dins de `pve01`: `grep -cE 'svm|vmx' /proc/cpuinfo` (més gran que 0) i `ls -l /dev/kvm`.

## Com es valida
- `make validate_equipment` (VirtualBox): totes les màquines existeixen, són clons enllaçats (disc diferencial), són a la xarxa interna que toca, cap no té NAT excepte `mikrotik0`, i `pve01` té la virtualització imbricada activa.
- Entrar per SSH amb salt per mikrotik0 (`ssh -J ...`) a un clon i comprovar hostname i IP per DHCP.
- Ping a 10.24.0.133 i entrar al web de Proxmox (`https://10.24.0.133:8006`).

## Problemes / coses a tenir en compte
- El DHCP el dona Kea des de `dhcp01` (`make deploy_dhcp`, vegeu [activitat4-dhcp.md](activitat4-dhcp.md)). Per a una prova sense Kea, `ROUTER_DHCP=1 make reset-routers` crea un DHCP provisional als routers.
- Els routers, `pve01` i `dhcp01` han d'estar encesos abans que els clons perquè aquests rebin IP.
- La virtualització niuada depèn de la CPU i de la versió de VirtualBox.
- El mòdul `kvm` del host ha d'estar descarregat perquè VirtualBox funcioni.
