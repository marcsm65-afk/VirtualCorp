# Activitat 3 - Ansible i VPN WireGuard (delegació 24)

Marc Sánchez Martínez · rang 10.24.0.0/16

## Requisits al node de control

`ansible-core`, `ansible-pylibssh`, `wireguard-tools` i VirtualBox. Les col·leccions s'instal·len amb `ansible-galaxy collection install -r requirements.yml`.

## Primera part: iniciar i aturar els routers

| Ordre | Què fa |
|---|---|
| `make start_routers` | Playbook `start_routers.yml`: rol `start_vm` per a cada router |
| `make stop_routers` | Playbook `stop_routers.yml`: rol `stop_vm` (aturada ACPI i espera) |

Executats dos cops cadascun: la primera execució fa 4 canvis i la segona 0.

## Segona part: WireGuard

`make configure_vpn` desa les claus de host dels routers a `known_hosts` (Ansible treballa amb `host_key_checking = True`) i executa `configure_wireguard.yml`, que en aquest ordre:

1. genera o llegeix les claus del client (`wireguard_client`, tasques `keys`) i crea el reenviament UDP de VirtualBox;
2. configura `mikrotik0` (`wireguard_server`);
3. escriu el fitxer del client (`wireguard_client`).

### Adreçament i variables

Els valors no secrets són a `automation/ansible/inventories/group_vars/all/vpn.yml`.

| Concepte | Valor |
|---|---|
| Xarxa del túnel | 10.24.10.0/24 (no se superposa amb cap xarxa de la delegació) |
| Servidor (`mikrotik0`, interfície `wg-vpn`) | 10.24.10.1, UDP 51820 |
| Client `sysadmin` | 10.24.10.2 |
| Reenviament | 127.0.0.1:51820/udp del node de control → `mikrotik0`:51820 (`natpf1`) |
| Endpoint | 127.0.0.1:51820 (client al mateix ordinador) |

`AllowedIPs` (túnel dividit): 10.24.10.0/24, 10.24.0.0/25 (planta baixa), 10.24.0.128/26 (privada), 10.24.0.192/27 (DMZ), 10.24.0.224/29 i 10.24.0.232/30 (enllaços, per gestionar els routers), 10.24.1.0/24, 10.24.2.0/24 i 10.24.3.0/25. La xarxa de direcció (10.24.3.128/25) en queda fora perquè l'enunciat demana que estigui aïllada.

Per a un client d'un altre ordinador: `ansible-playbook playbooks/configure_wireguard.yml -e vpn_forward_listen=0.0.0.0 -e vpn_endpoint_host=<adreça>`, i obrir el port al tallafoc del node.

### Tallafoc a `mikrotik0`

- `input`: accepta UDP 51820 per `ether1`; des del túnel només ICMP, SSH i DNS; la resta del túnel es descarta.
- `forward`: des del túnel només cap a la llista `vpn-autoritzades`; la resta es descarta, també la sortida a Internet.
- Les regles `accept` es posen davant de la primera `drop` de la cadena.

### Encaminament de tornada

No hi ha NAT entre el túnel i les xarxes internes. La instància RIP de `mikrotik0` redistribueix les xarxes connectades, i per això els altres routers aprenen 10.24.10.0/24 sense configurar-hi res (comprovat a `mikrotik3`: ruta `DAr 10.24.10.0/24` via 10.24.0.233).

### Claus

La clau privada i el fitxer del client són a `artifacts/vpn/` (directori 0700, fitxers 0600, ignorat per Git). Les tasques que els toquen porten `no_log: true`. La clau privada del servidor la genera RouterOS i no en surt.

### Activar el túnel

```bash
sudo wg-quick up ./artifacts/vpn/vcorp-sysadmin.conf
sudo wg-quick down ./artifacts/vpn/vcorp-sysadmin.conf
```

## Proves

Client: una VM Debian temporal amb NAT, fora de les xarxes de VirtualCorp, amb el mateix fitxer i l'endpoint 10.0.2.2 (l'ordinador amfitrió vist des del NAT de VirtualBox).

| Prova | Resultat |
|---|---|
| Segona execució del playbook | 0 canvis; 1 interfície, 1 adreça, 1 peer i 9 regles |
| Handshake a RouterOS | `last-handshake=47s` |
| Ping a 10.24.10.1 i als routers 1, 2 i 3 | Correcte |
| Ping a pve01, websrv, dbsrv i printer0-3 | Correcte (un equip per cada xarxa autoritzada) |
| Ports 22 de mikrotik0 i 22 i 8006 de pve01 | Oberts pel túnel |
| Direcció, forçant la ruta al client | Bloquejat pel tallafoc |
| Internet amb el túnel actiu | Surt directament, no pel túnel |
| Desactivar el túnel, reiniciar `mikrotik0` i reactivar-lo | Torna a funcionar i el playbook dona 0 canvis |
