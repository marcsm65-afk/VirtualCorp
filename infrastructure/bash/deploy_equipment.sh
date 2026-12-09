#!/usr/bin/env bash
# make deploy_equipment
# Clons enllacats (linked clones) de les plantilles + pve01.
# Variables: SKIP_PVE=1 per no desplegar pve01; NO_START=1 per no arrencar els clons.

_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$_HERE/equipment_lib.sh"
# shellcheck disable=SC1091
source "$_HERE/equipment.conf.sh"

need_cmd "$VBM"
for t in "$TPL_SERVER_NAME" "$TPL_DESKTOP_NAME"; do
  vm_exists "$t" || { log_err "Falta la plantilla $t. Executa 'make create_templates' primer."; exit 1; }
done

deploy_clone() {
  local name="$1" kind="$2" net="$3" ram="$4" cpus="$5" autostart="${6:-}" tpl
  case "$kind" in
    server|printer) tpl="$TPL_SERVER_NAME" ;;
    desktop)        tpl="$TPL_DESKTOP_NAME" ;;
    *) log_err "Tipus desconegut '$kind' per $name"; return 1 ;;
  esac
  case " $VALID_INTNETS " in *" $net "*) ;; *) log_err "Xarxa '$net' no valida per $name"; return 1 ;; esac

  if vm_exists "$name"; then
    log_warn "$name ja existeix, el salto"
    return 0
  fi
  log_info "Clonant $name ($kind) -> xarxa $net"
  vbm clonevm "$tpl" --snapshot "$TPL_SNAPSHOT" --options link --name "$name" \
    --groups "$VM_EQUIPMENT_GROUP" --register >/dev/null
  # Una sola targeta, a la xarxa interna (DHCP). Mai NAT.
  # Intel 82540EM i no virtio: amb virtio, VirtualBox 7.0 entrega sense dividir els
  # paquets agrupats que envia RouterOS i les descarregues grans s'aturen.
  vbm modifyvm "$name" --memory "$ram" --cpus "$cpus" \
    --nic1 intnet --intnet1 "$net" --nictype1 82540EM --cableconnected1 on \
    --nic2 none --nic3 none --nic4 none
  # clonevm hereta el grup de la plantilla; el fixem aqui
  vbm modifyvm "$name" --groups "$VM_EQUIPMENT_GROUP"
  # MAC fixa segons el pla d'adrecament: les reserves DHCP sobreviuen a un redesplegament
  local mac; mac="$(plan_mac "$name")"
  [ -z "$mac" ] || vbm modifyvm "$name" --macaddress1 "$mac"
  # El serial DMI es el que el servei firstboot fa servir com a hostname
  vbm setextradata "$name" "VBoxInternal/Devices/pcbios/0/Config/DmiSystemSerial" "$name"
  vbm setextradata "$name" "VBoxInternal/Devices/pcbios/0/Config/DmiSystemProduct" "VirtualCorp-$kind"
  [ "${NO_START:-0}" = "1" ] || [ "$autostart" = "no" ] || vbm startvm "$name" --type headless >/dev/null
}

for row in "${EQUIPMENT[@]}"; do
  IFS='|' read -r n k net ram cpus autostart <<<"$row"
  deploy_clone "$n" "$k" "$net" "$ram" "$cpus" "$autostart"
done
log_ok "Clons desplegats"

if [ "${SKIP_PVE:-0}" != "1" ]; then
  bash "$_HERE/deploy_pve01.sh"
fi

log_ok "Equips desplegats. Valida amb: make validate_equipment"
