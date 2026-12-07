# Inventari Ansible dels serveis. Les MAC surten dels recursos de Proxmox: si
# canvien, Terraform torna a escriure el fitxer. No s'edita a ma ni es versiona.
locals {
  ansible_inventory = {
    all = {
      children = {
        proxmox_lxc = {
          children = {
            terraform_services = {
              hosts = {
                dhcp01 = {
                  hostname          = proxmox_virtual_environment_container.dhcp01.initialization[0].hostname
                  vcorp_vm_id       = proxmox_virtual_environment_container.dhcp01.vm_id
                  vcorp_mac_address = proxmox_virtual_environment_container.dhcp01.network_interface[0].mac_address
                  vcorp_network     = var.service_network
                  vcorp_ipv4_cidr   = var.dhcp01.ipv4_cidr
                  ansible_host      = split("/", var.dhcp01.ipv4_cidr)[0]
                }
                # Sense IP: la dona Kea amb una reserva
                dns01 = {
                  hostname          = proxmox_virtual_environment_container.dns01.initialization[0].hostname
                  vcorp_vm_id       = proxmox_virtual_environment_container.dns01.vm_id
                  vcorp_mac_address = proxmox_virtual_environment_container.dns01.network_interface[0].mac_address
                  vcorp_network     = var.service_network
                }
              }
            }
            kea_dhcp = { hosts = { dhcp01 = {} } }
            bind_dns = { hosts = { dns01 = {} } }
          }
        }
      }
    }
  }
}

resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../../../automation/ansible/inventories/proxmox_lxc.yml"
  content         = "# Generat per Terraform. No l'editeu.\n${yamlencode(local.ansible_inventory)}"
  file_permission = "0644"
}
