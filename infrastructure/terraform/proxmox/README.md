# Terraform: contenidors de servei a Proxmox

Crea a `pve01` els contenidors LXC dels serveis de VirtualCorp (delegació 24). Terraform crea el contenidor, la xarxa i l'accés inicial; Ansible instal·la i configura el servei.

Versions: Terraform 1.17.3 (mínim 1.6) i proveïdor `bpg/proxmox` 0.112.x, fixat a `.terraform.lock.hcl`.

## Credencials

`make prepare_proxmox` crea a `pve01` l'usuari `terraform@pve`, el rol `TerraformVCorp` amb els permisos mínims (només a `/vms`, `/storage/local`, `/storage/local-lvm`, `/sdn/zones/localnetwork` i `/nodes/pve01`) i el token `deploy`. El secret es desa a `terraform.local.tfvars` (permisos 0600, ignorat per Git). Si el fitxer es perd, la mateixa ordre refà el token.

L'estat (`terraform.tfstate`), `.terraform/` i els plans desats tampoc no es versionen.

## Ús

| Ordre (des de l'arrel del repositori) | Què fa |
|---|---|
| `make terraform_plan` | `init` i `plan` |
| `make terraform_apply` | `init`, `validate`, `plan` i aplica exactament aquell pla |
| `make deploy_dhcp` | Desplegament complet del DHCP |
| `make deploy_dns` | Desplegament complet del DHCP i el DNS |

L'API s'abasta per WireGuard si el túnel està actiu. Si no, `automation/scripts/with_pve_api.sh` obre un túnel SSH temporal a través de `mikrotik0`.

La primera vegada la plantilla Debian 13 (124 MB) triga uns 20 minuts a baixar: RouterOS CHR amb llicència gratuïta limita cada interfície a 1 Mbit/s.

## Recursos

| Recurs | ID | Adreça | Passarel·la | Bridge | MAC | CPU / RAM / disc |
|---|---|---|---|---|---|---|
| `dhcp01` | 201 | 10.24.0.136/26 (fixa) | 10.24.0.129 | `vmbr0` (xarxa `privada`) | 02:00:00:00:00:88 | 1 / 512 MB / 6 GB |
| `dns01` | 202 | DHCP (reserva 10.24.0.137) | per DHCP | `vmbr0` (xarxa `privada`) | 02:00:00:00:00:89 | 1 / 512 MB / 6 GB |

Plantilla: `debian-13-standard_13.6-1_amd64`, comprovada amb el sha512 publicat per Proxmox.

`inventory.tf` escriu l'inventari Ansible dels serveis (`automation/ansible/inventories/proxmox_lxc.yml`, no versionat).

Els contenidors són sense privilegis. L'única funció activada és `nesting`, que el systemd de Debian 13 necessita per crear els seus espais de noms.

Si es recrea un contenidor, la seva clau SSH canvia: cal `ssh-keygen -R <IP>` abans d'executar Ansible.
