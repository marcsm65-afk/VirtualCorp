#!/usr/bin/env bash
# Versions fixes dels ISOs i parametres de l'activitat 2.
# Tot es pot sobreescriure des del .env (valors per defecte aqui).

# --- Debian ---------------------------------------------------------------
DEBIAN_VERSION="${DEBIAN_VERSION:-13.7.0}"
DEBIAN_ISO_NAME="debian-${DEBIAN_VERSION}-amd64-netinst.iso"
# La URL de l'enunciat (debian-cd/13.7.0/...) dona 404 des que va sortir la 13.8.0:
# Debian mou les versions antigues a l'arxiu. Es canvia conscientment a l'arxiu
# oficial, mantenint la mateixa versio i el mateix sha256.
DEBIAN_ISO_URL="${DEBIAN_ISO_URL:-https://cdimage.debian.org/cdimage/archive/${DEBIAN_VERSION}/amd64/iso-cd/${DEBIAN_ISO_NAME}}"
# Del fitxer oficial SHA256SUMS de Debian. Si no coincideix, el desplegament s'atura.
DEBIAN_ISO_SHA256="${DEBIAN_ISO_SHA256:-a7ef94ac2fb9a7fec454552abd629b7cc9d5155c886165a45649f5ce6167e355}"

# --- Proxmox VE -----------------------------------------------------------
PVE_VERSION="${PVE_VERSION:-9.2-1}"
PVE_ISO_NAME="proxmox-ve_${PVE_VERSION}.iso"
PVE_ISO_URL="${PVE_ISO_URL:-https://download.proxmox.com/iso/${PVE_ISO_NAME}}"
# Del fitxer oficial SHA256SUMS de Proxmox
PVE_ISO_SHA256="${PVE_ISO_SHA256:-4e88fe416df9b527624a175f24c9aa07c714d3332afb1ee3dbf3879573ef2c6c}"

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
