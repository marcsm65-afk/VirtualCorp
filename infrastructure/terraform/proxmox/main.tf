terraform {
  required_version = ">= 1.6"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.112.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = "${var.proxmox_api_token_id}=${var.proxmox_api_token_secret}"
  # pve01 fa servir el certificat autosignat de la instal.lacio
  insecure = var.proxmox_insecure
}

locals {
  # Claus publiques d'administracio: la de l'alumne i la del professor
  ssh_public_keys = [for f in var.ssh_public_key_files : trimspace(file("${path.module}/${f}"))]
}

# Plantilla oficial Debian 13, baixada al node i comprovada amb el sha512
resource "proxmox_download_file" "debian13" {
  node_name          = var.proxmox_node
  datastore_id       = var.template_datastore
  content_type       = "vztmpl"
  url                = var.template_url
  checksum           = var.template_sha512
  checksum_algorithm = "sha512"
  overwrite          = false
  # RouterOS CHR amb llicencia gratuita limita cada interficie a 1 Mbit/s:
  # els 124 MB de la plantilla triguen uns 17 minuts.
  upload_timeout = 3600
}

# Servidor DHCP (Kea). IP fixa: ha d'arrencar abans que hi hagi DHCP.
resource "proxmox_virtual_environment_container" "dhcp01" {
  node_name     = var.proxmox_node
  vm_id         = var.dhcp01.vm_id
  description   = "Kea DHCP de VirtualCorp. Gestionat per Terraform."
  tags          = ["terraform", "vcorp"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  # systemd de Debian 13 necessita espais de noms propis dins del contenidor.
  # Es l'unica funcio extra i no treu el mode sense privilegis.
  features {
    nesting = true
  }

  cpu {
    cores = var.dhcp01.cores
  }

  memory {
    dedicated = var.dhcp01.memory_mb
    swap      = var.dhcp01.memory_mb
  }

  disk {
    datastore_id = var.container_datastore
    size         = var.dhcp01.disk_gb
  }

  network_interface {
    name        = "eth0"
    bridge      = var.bridge
    mac_address = var.dhcp01.mac
  }

  initialization {
    hostname = "dhcp01"

    dns {
      domain  = var.search_domain
      servers = [var.bootstrap_dns]
    }

    ip_config {
      ipv4 {
        address = var.dhcp01.ipv4_cidr
        gateway = var.gateway
      }
    }

    user_account {
      keys = local.ssh_public_keys
    }
  }

  operating_system {
    template_file_id = proxmox_download_file.debian13.id
    type             = "debian"
  }
}

# Servidor DNS (BIND9). Sense IP estatica: Kea li dona 10.24.0.137 amb una
# reserva lligada a aquesta MAC.
resource "proxmox_virtual_environment_container" "dns01" {
  node_name     = var.proxmox_node
  vm_id         = var.dns01.vm_id
  description   = "BIND9 de VirtualCorp. Gestionat per Terraform."
  tags          = ["terraform", "vcorp"]
  unprivileged  = true
  started       = true
  start_on_boot = true

  # systemd de Debian 13 necessita espais de noms propis dins del contenidor.
  # Es l'unica funcio extra i no treu el mode sense privilegis.
  features {
    nesting = true
  }

  cpu {
    cores = var.dns01.cores
  }

  memory {
    dedicated = var.dns01.memory_mb
    swap      = var.dns01.memory_mb
  }

  disk {
    datastore_id = var.container_datastore
    size         = var.dns01.disk_gb
  }

  network_interface {
    name        = "eth0"
    bridge      = var.bridge
    mac_address = var.dns01.mac
  }

  initialization {
    hostname = "dns01"

    dns {
      domain  = var.search_domain
      servers = [var.bootstrap_dns]
    }

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      keys = local.ssh_public_keys
    }
  }

  operating_system {
    template_file_id = proxmox_download_file.debian13.id
    type             = "debian"
  }
}
