#!/usr/bin/env bash
# Versions fixes dels ISOs i parametres de l'activitat 2.
# Tot es pot sobreescriure des del .env (valors per defecte aqui).

# --- Debian ---------------------------------------------------------------
DEBIAN_VERSION="${DEBIAN_VERSION:-13.7.0}"
DEBIAN_ISO_NAME="debian-${DEBIAN_VERSION}-amd64-netinst.iso"
DEBIAN_ISO_URL="${DEBIAN_ISO_URL:-https://cdimage.debian.org/cdimage/archive/${DEBIAN_VERSION}/amd64/iso-cd/${DEBIAN_ISO_NAME}}"
# Opcional: si es posa el sha256 es comprova despres de descarregar
DEBIAN_ISO_SHA256="${DEBIAN_ISO_SHA256:-}"

# --- Proxmox VE -----------------------------------------------------------
PVE_VERSION="${PVE_VERSION:-9.2-1}"
PVE_ISO_NAME="proxmox-ve_${PVE_VERSION}.iso"
PVE_ISO_URL="${PVE_ISO_URL:-https://enterprise.proxmox.com/iso/${PVE_ISO_NAME}}"
PVE_ISO_SHA256="${PVE_ISO_SHA256:-}"

# --- Directoris -----------------------------------------------------------
ISO_DIR="${ISO_DIR:-$HOME/.cache/vcorp/iso}"
BUILD_DIR="${BUILD_DIR:-$HOME/.cache/vcorp/build}"

# --- Plantilles -----------------------------------------------------------
TPL_SERVER_NAME="${TPL_SERVER_NAME:-tpl-debian-server}"
TPL_DESKTOP_NAME="${TPL_DESKTOP_NAME:-tpl-debian-desktop}"
TPL_SNAPSHOT="${TPL_SNAPSHOT:-base}"
TPL_SERVER_DISK_MB="${TPL_SERVER_DISK_MB:-10240}"
TPL_DESKTOP_DISK_MB="${TPL_DESKTOP_DISK_MB:-16384}"
TPL_SERVER_RAM_MB="${TPL_SERVER_RAM_MB:-1024}"
TPL_DESKTOP_RAM_MB="${TPL_DESKTOP_RAM_MB:-2048}"
TPL_INSTALL_TIMEOUT_MIN="${TPL_INSTALL_TIMEOUT_MIN:-120}"

# --- pve01 (IP estatica, es l'unic equip sense DHCP) ------------------------
PVE_VM_NAME="${PVE_VM_NAME:-pve01}"
PVE_FQDN="${PVE_FQDN:-pve01.vcorp24.local}"
PVE_NET="${PVE_NET:-privada}"
PVE_CIDR="${PVE_CIDR:-10.24.0.133/26}"
PVE_GATEWAY="${PVE_GATEWAY:-10.24.0.129}"
PVE_DNS="${PVE_DNS:-10.24.0.129}"
PVE_RAM_MB="${PVE_RAM_MB:-3072}"
PVE_CPUS="${PVE_CPUS:-2}"
PVE_DISK_MB="${PVE_DISK_MB:-61440}"
PVE_INSTALL_TIMEOUT_MIN="${PVE_INSTALL_TIMEOUT_MIN:-45}"
