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
Estan a `infrastructure/bash/versions.sh` (es poden canviar des del `.env`): Debian `13.7.0` netinst i Proxmox VE `9.2-1`.

RAM: per caber en un host de 16 GB, els servidors tenen 512 MB, les impressores 256 MB, els escriptoris 768 MB i pve01 3 GB (es canvia a `equipment.conf.sh` i amb `PVE_RAM_MB`).

## Com funcionen les plantilles
1. Es descarrega l'ISO netinst i es "remasteritza" amb `xorriso`: li afegeixo a l'initrd el `preseed.cfg`, les claus públiques i un servei de primer arrencada, i canvio `isolinux.cfg` perquè arrenqui sol amb el preseed.
2. La plantilla s'instal·la sola. **Només durant la instal·lació** té NAT (per baixar paquets); quan acaba l'apago, li trec la targeta de xarxa i faig un snapshot `base`.
3. Usuari `sysadmin` sense contrasenya (root bloquejat), amb `sudo` i amb les claus del professor (`vcorp_auditor.pub`) i la meva (`vcorp_sysadmin.pub`) a `authorized_keys`. No hi ha cap clau privada al repo.

## Clons
Cada equip és un *linked clone* del snapshot `base`, amb una sola targeta en la xarxa interna que toca i **DHCP**. Com que no hi ha guest additions, el nom de cada màquina es passa pel número de sèrie DMI (`setextradata`) i el servei `vcorp-firstboot` el fa servir de hostname i regenera les claus SSH del host i el machine-id.

Llista d'equips a `infrastructure/bash/equipment.conf.sh`. Els noms i les adreces segueixen `docs/statement.html`; el pla complet (IP i MAC) és a `configs/address-plan.tsv`, i `deploy_equipment` fixa a cada VM la MAC del pla.

## pve01
Proxmox s'instal·la sol amb un `answer.toml` (generat per `deploy_pve01.sh`) i `proxmox-auto-install-assistant prepare-iso`. És l'únic equip amb IP **estàtica**: 10.24.0.133/26 a la xarxa `privada` (gateway 10.24.0.129). Té la virtualització niuada activada (`--nested-hw-virt on`). Les claus SSH de root són les mateixes dues. La contrasenya de root es genera i es guarda a `.secrets/` (que està al `.gitignore`).

## Xarxes internes
Noms exactes: `dmz`, `privada`, `pl0`, `pl1`, `pl2`, `pl3`, `pl3_direccio`, `rt0_1`, `rt1_2`, `rt2_3`. Només router0 té NAT.

## Com es valida
- `make validate_equipment` (VirtualBox).
- Entrar per SSH amb salt per mikrotik0 (`ssh -J ...`) a un clon i comprovar hostname i IP per DHCP.
- Ping a 10.24.0.133 i entrar al web de Proxmox (`https://10.24.0.133:8006`).

## Problemes / coses a tenir en compte
- Els servidors DHCP es configuren sols amb `make reset-routers` (`generate_dhcp_config` a `router_base.sh`): un per cada xarxa d'equips, cap als enllaços `rt*`. El rang comença a la porta d'enllaç + 20, així la 10.24.0.133 de `pve01` queda fora. El DNS és mikrotik0 (10.24.0.225).
- Els routers han d'estar encesos abans que els clons perquè aquests rebin IP.
- La virtualització niuada depèn de la CPU i de la versió de VirtualBox.
- El mòdul `kvm` del host ha d'estar descarregat perquè VirtualBox funcioni.
