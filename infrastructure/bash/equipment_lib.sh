#!/usr/bin/env bash
# Funcions comunes de l'activitat 2 (plantilles + equips).
# Es fa "source" des dels altres scripts.

_EQ_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="${REPO_ROOT:-$(cd "$_EQ_DIR/../.." && pwd)}"

# shellcheck disable=SC1091
source "$_EQ_DIR/common.sh"
# shellcheck disable=SC1091
source "$_EQ_DIR/versions.sh"

set -euo pipefail

VBM="${VBOXMANAGE_BIN:-VBoxManage}"
VBOX_ROOT_GROUP="${VBOX_ROOT_GROUP:-/VirtualCorp}"
VM_TEMPLATES_GROUP="${VM_TEMPLATES_GROUP:-$VBOX_ROOT_GROUP/Templates}"
VM_EQUIPMENT_GROUP="${VM_EQUIPMENT_GROUP:-$VBOX_ROOT_GROUP/Equips}"
SYSADMIN_PUB_KEY_FILE="${SYSADMIN_PUB_KEY_FILE:-$REPO_ROOT/configs/ssh/vcorp_sysadmin.pub}"
AUDIT_PUB_KEY_FILE="${AUDIT_PUB_KEY_FILE:-$REPO_ROOT/configs/ssh/vcorp_auditor.pub}"

# Si els paths venen relatius (del .env) els fem relatius al repo
case "$SYSADMIN_PUB_KEY_FILE" in /*) ;; *) SYSADMIN_PUB_KEY_FILE="$REPO_ROOT/$SYSADMIN_PUB_KEY_FILE";; esac
case "$AUDIT_PUB_KEY_FILE" in /*) ;; *) AUDIT_PUB_KEY_FILE="$REPO_ROOT/$AUDIT_PUB_KEY_FILE";; esac

vbm() { "$VBM" "$@"; }

need_cmd() {
  local c
  for c in "$@"; do
    command -v "$c" >/dev/null 2>&1 || { log_err "Falta l'eina '$c' (instal.la-la i torna a provar)"; exit 1; }
  done
}

vm_exists() { vbm showvminfo "$1" >/dev/null 2>&1; }

vm_state() {
  vbm showvminfo "$1" --machinereadable 2>/dev/null | sed -n 's/^VMState="\(.*\)"$/\1/p'
}

vm_dir() {
  local cfg
  cfg="$(vbm showvminfo "$1" --machinereadable | sed -n 's/^CfgFile="\(.*\)"$/\1/p')"
  dirname "$cfg"
}

wait_poweroff() {
  local vm="$1" timeout_min="$2" waited=0
  log_info "Esperant que '$vm' s'apagui (maxim ${timeout_min} min)..."
  while [ "$(vm_state "$vm")" != "poweroff" ]; do
    sleep 15
    waited=$((waited + 15))
    if [ "$waited" -ge $((timeout_min * 60)) ]; then
      log_err "Temps esgotat esperant '$vm'. Mira la consola de VirtualBox."
      return 1
    fi
  done
}

# download_iso URL FILE [SHA256]
download_iso() {
  local url="$1" file="$2" sha="${3:-}"
  mkdir -p "$ISO_DIR"
  if [ ! -s "$ISO_DIR/$file" ]; then
    log_info "Descarregant $file ..."
    curl -fL --retry 3 -o "$ISO_DIR/$file.part" "$url"
    mv "$ISO_DIR/$file.part" "$ISO_DIR/$file"
  else
    log_info "ISO $file ja descarregada"
  fi
  if [ -n "$sha" ]; then
    echo "$sha  $ISO_DIR/$file" | sha256sum -c - >/dev/null \
      || { log_err "El sha256 de $file no quadra"; exit 1; }
    log_ok "sha256 de $file correcte"
  else
    log_warn "No hi ha sha256 configurat per $file (sha256 actual: $(sha256sum "$ISO_DIR/$file" | cut -d' ' -f1))"
  fi
}

check_keys() {
  [ -s "$SYSADMIN_PUB_KEY_FILE" ] || { log_err "No trobo la clau de l'alumne: $SYSADMIN_PUB_KEY_FILE (fes 'make ssh-keys')"; exit 1; }
  [ -s "$AUDIT_PUB_KEY_FILE" ]    || { log_err "No trobo la clau del professor: $AUDIT_PUB_KEY_FILE"; exit 1; }
}

# plan_mac NOM -> MAC del pla d'adrecament en format VirtualBox (buit si no en te)
ADDRESS_PLAN="${ADDRESS_PLAN:-$REPO_ROOT/configs/address-plan.tsv}"
plan_mac() {
  awk -F'\t' -v n="$1" '$1 == n && $4 != "-" { gsub(":", "", $4); print toupper($4) }' "$ADDRESS_PLAN"
}
