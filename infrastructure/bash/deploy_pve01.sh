#!/usr/bin/env bash
# Desplega pve01: Proxmox VE (versio fixa) instal.lat de forma desatesa amb answer.toml,
# IP estatica, virtualitzacio niuada activada.

_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$_HERE/equipment_lib.sh"

need_cmd "$VBM" curl openssl
check_keys

if vm_exists "$PVE_VM_NAME"; then
  log_warn "$PVE_VM_NAME ja existeix, el salto (make delete_equipment per refer-lo)"
  exit 0
fi

ASSISTANT="${PVE_ASSISTANT:-proxmox-auto-install-assistant}"
if ! command -v "$ASSISTANT" >/dev/null 2>&1; then
  log_err "Falta '$ASSISTANT'. Es del paquet proxmox-auto-install-assistant (repo de Proxmox)."
  log_err "Instal.la'l (o fes servir un contenidor Debian 13 amb el repo de Proxmox) i indica'l amb PVE_ASSISTANT=/ruta"
  exit 1
fi

download_iso "$PVE_ISO_URL" "$PVE_ISO_NAME" "$PVE_ISO_SHA256"

# --- Contrasenya de root (no es puja a git: .secrets/ ha d'estar al .gitignore) ---
SECRETS="$REPO_ROOT/.secrets"; mkdir -p "$SECRETS"; chmod 700 "$SECRETS"
if [ ! -s "$SECRETS/pve_root_password" ]; then
  openssl rand -base64 18 | tr -d '\n' > "$SECRETS/pve_root_password"
  chmod 600 "$SECRETS/pve_root_password"
  log_warn "Contrasenya de root de pve01 generada a .secrets/pve_root_password (NO la pugis a git)"
fi
PW_HASH="$(openssl passwd -6 "$(cat "$SECRETS/pve_root_password")")"

# --- answer.toml ---
W="$BUILD_DIR/pve"; rm -rf "$W"; mkdir -p "$W"
ANS="$W/answer.toml"
KEYS="$(for f in "$SYSADMIN_PUB_KEY_FILE" "$AUDIT_PUB_KEY_FILE"; do printf '  "%s",\n' "$(head -n1 "$f")"; done)"
cat > "$ANS" <<EOF
[global]
keyboard = "es"
country = "es"
fqdn = "$PVE_FQDN"
mailto = "root@vcorp24.local"
timezone = "Europe/Madrid"
root-password-hashed = "$PW_HASH"
root-ssh-keys = [
$KEYS
]
reboot-mode = "power-off"

[network]
source = "from-answer"
cidr = "$PVE_CIDR"
dns = "$PVE_DNS"
gateway = "$PVE_GATEWAY"

[network.interface-name-pinning]
enabled = false

[network.filter]
ID_NET_NAME = "en*"

[disk-setup]
filesystem = "ext4"
disk-list = ["sda"]
EOF

log_info "Validant answer.toml"
"$ASSISTANT" validate-answer "$ANS" || { log_err "answer.toml no valid"; exit 1; }

OUT="$BUILD_DIR/$PVE_VM_NAME-auto.iso"
rm -f "$OUT"
log_info "Preparant ISO desatesa de Proxmox ${PVE_VERSION}"
"$ASSISTANT" prepare-iso "$ISO_DIR/$PVE_ISO_NAME" --fetch-from iso --answer-file "$ANS" --output "$OUT"

# --- VM ---
log_info "Creant VM $PVE_VM_NAME"
vbm createvm --name "$PVE_VM_NAME" --ostype Debian_64 --register --groups "$VM_EQUIPMENT_GROUP" >/dev/null
vbm modifyvm "$PVE_VM_NAME" --memory "$PVE_RAM_MB" --cpus "$PVE_CPUS" --vram 16 --graphicscontroller vmsvga \
  --ioapic on --boot1 dvd --boot2 disk --boot3 none --boot4 none \
  --nic1 intnet --intnet1 "$PVE_NET" --nictype1 82540EM --nicpromisc1 allow-all \
  --nested-hw-virt on --audio-driver none --usb off \
  || { log_err "No s'ha pogut activar --nested-hw-virt (VirtualBox/CPU no ho suporten?)"; exit 1; }
# Promiscu: els contenidors surten pel bridge amb la seva propia MAC.
PVE_MAC="$(plan_mac "$PVE_VM_NAME")"
[ -z "$PVE_MAC" ] || vbm modifyvm "$PVE_VM_NAME" --macaddress1 "$PVE_MAC"
D="$(vm_dir "$PVE_VM_NAME")"
vbm createmedium disk --filename "$D/$PVE_VM_NAME.vdi" --size "$PVE_DISK_MB" --format VDI >/dev/null
vbm storagectl "$PVE_VM_NAME" --name SATA --add sata --controller IntelAhci
vbm storageattach "$PVE_VM_NAME" --storagectl SATA --port 0 --device 0 --type hdd --medium "$D/$PVE_VM_NAME.vdi"
vbm storagectl "$PVE_VM_NAME" --name IDE --add ide
vbm storageattach "$PVE_VM_NAME" --storagectl IDE --port 0 --device 0 --type dvddrive --medium "$OUT"
vbm setextradata "$PVE_VM_NAME" "VBoxInternal/Devices/pcbios/0/Config/DmiSystemSerial" "$PVE_VM_NAME"

log_info "Instal.lant Proxmox (desatès)..."
vbm startvm "$PVE_VM_NAME" --type headless >/dev/null
wait_poweroff "$PVE_VM_NAME" "$PVE_INSTALL_TIMEOUT_MIN"

vbm storageattach "$PVE_VM_NAME" --storagectl IDE --port 0 --device 0 --type dvddrive --medium emptydrive
vbm modifyvm "$PVE_VM_NAME" --boot1 disk --boot2 none
vbm startvm "$PVE_VM_NAME" --type headless >/dev/null
log_ok "$PVE_VM_NAME instal.lat i arrencat: $PVE_CIDR (web: https://${PVE_CIDR%/*}:8006)"
