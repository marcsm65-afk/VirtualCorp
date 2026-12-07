# ---- Acces a Proxmox ----
variable "proxmox_endpoint" {
  description = "URL de l'API de Proxmox VE"
  type        = string
  default     = "https://10.24.0.133:8006/"
}

variable "proxmox_insecure" {
  description = "Accepta el certificat autosignat de pve01"
  type        = bool
  default     = true
}

variable "proxmox_node" {
  description = "Nom del node Proxmox"
  type        = string
  default     = "pve01"
}

variable "proxmox_api_token_id" {
  description = "Identificador del token (usuari@reialme!token). Va a terraform.local.tfvars"
  type        = string
}

variable "proxmox_api_token_secret" {
  description = "Secret del token. Va a terraform.local.tfvars, mai a Git"
  type        = string
  sensitive   = true
}

# ---- Plantilla ----
variable "template_url" {
  description = "Plantilla LXC oficial de Debian 13"
  type        = string
  default     = "http://download.proxmox.com/images/system/debian-13-standard_13.6-1_amd64.tar.zst"
}

variable "template_sha512" {
  description = "sha512 de la plantilla, publicat a l'index de Proxmox (pveam)"
  type        = string
  default     = "4c0c27ca6ceab5ef0b84db57825a00f26157ef1854bafe97297813e1cbe8ecb8cc9c453cab6b3b0efe1ba193a50c47ece1e41d950e411b8730b835b71e9e754b"
}

variable "template_datastore" {
  description = "Emmagatzematge amb contingut VZTemplate"
  type        = string
  default     = "local"
}

# ---- Contenidors ----
variable "container_datastore" {
  description = "Emmagatzematge dels discos dels contenidors"
  type        = string
  default     = "local-lvm"
}

variable "ssh_public_key_files" {
  description = "Claus publiques autoritzades, relatives a aquest directori"
  type        = list(string)
  default = [
    "../../../configs/ssh/vcorp_sysadmin.pub",
    "../../../configs/ssh/vcorp_auditor.pub",
  ]
}

variable "bridge" {
  description = "Bridge de pve01 connectat a la xarxa interna privada"
  type        = string
  default     = "vmbr0"
}

variable "gateway" {
  description = "Passarel.la de la xarxa privada (mikrotik0)"
  type        = string
  default     = "10.24.0.129"
}

variable "search_domain" {
  description = "Domini intern de la delegacio"
  type        = string
  default     = "marcsanchezfp24.lan"
}

variable "bootstrap_dns" {
  description = "DNS provisional dels serveis que arrenquen abans que dns01"
  type        = string
  default     = "8.8.8.8"
}

variable "dhcp01" {
  description = "Identitat i recursos del contenidor dhcp01"
  type = object({
    vm_id     = number
    ipv4_cidr = string
    mac       = string
    cores     = number
    memory_mb = number
    disk_gb   = number
  })
  default = {
    vm_id     = 201
    ipv4_cidr = "10.24.0.136/26"
    mac       = "02:00:00:00:00:88" # MAC local; 0x88 = 136
    cores     = 1
    memory_mb = 512
    disk_gb   = 6
  }
}

variable "dns01" {
  description = "Identitat i recursos del contenidor dns01 (IP per DHCP)"
  type = object({
    vm_id     = number
    mac       = string
    cores     = number
    memory_mb = number
    disk_gb   = number
  })
  default = {
    vm_id     = 202
    mac       = "02:00:00:00:00:89" # MAC local; 0x89 = 8 * 16 + 9 = 137
    cores     = 1
    memory_mb = 512
    disk_gb   = 6
  }
}

variable "service_network" {
  description = "Xarxa de VirtualCorp on son els contenidors de servei"
  type        = string
  default     = "privada"
}
