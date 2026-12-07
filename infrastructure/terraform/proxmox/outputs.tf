output "dhcp01" {
  description = "Dades del contenidor dhcp01"
  value = {
    vm_id = proxmox_virtual_environment_container.dhcp01.vm_id
    ipv4  = var.dhcp01.ipv4_cidr
    mac   = proxmox_virtual_environment_container.dhcp01.network_interface[0].mac_address
  }
}
