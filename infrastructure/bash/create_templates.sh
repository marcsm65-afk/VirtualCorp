#!/usr/bin/env bash
# make create_templates
# Crea les plantilles Debian (server i desktop) amb instal.lacio desatesa.
# El preseed, les claus SSH i el servei firstboot s'injecten a l'initrd del netinst.
# Durant la instal.lacio la plantilla usa NAT (nomes aqui) per baixar paquets;
# en acabar es treu la targeta de xarxa i es fa un snapshot "base".

_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$_HERE/equipment_lib.sh"

PRESEED_DIR="$REPO_ROOT/configs/preseed"

need_cmd "$VBM" xorriso cpio gzip curl sha256sum
check_keys
download_iso "$DEBIAN_ISO_URL" "$DEBIAN_ISO_NAME" "$DEBIAN_ISO_SHA256"

# build_iso KIND  -> escriu $BUILD_DIR/debian-KIND-preseed.iso
build_iso() {
  local kind="$1" w="$BUILD_DIR/$1"
  local src="$ISO_DIR/$DEBIAN_ISO_NAME" out="$BUILD_DIR/debian-$1-preseed.iso"
  rm -rf "$w"; mkdir -p "$w/overlay/keys" "$w/overlay/firstboot"

  log_info "[$kind] extraient initrd de l'ISO"
  xorriso -osirrox on -indev "$src" -extract /install.amd/initrd.gz "$w/initrd.gz" >/dev/null 2>&1 \
    || { log_err "No trobo /install.amd/initrd.gz a l'ISO"; exit 1; }
  xorriso -osirrox on -indev "$src" -extract /isolinux/isolinux.cfg "$w/isolinux.cfg.orig" >/dev/null 2>&1 \
    || { log_err "L'ISO no te /isolinux/isolinux.cfg (arrencada BIOS). Revisa la versio d'ISO."; exit 1; }

  cat "$PRESEED_DIR/preseed-common.cfg" "$PRESEED_DIR/$kind.cfg" > "$w/overlay/preseed.cfg"
  cp "$PRESEED_DIR/late.sh" "$w/overlay/late.sh"
  cp "$PRESEED_DIR/vcorp-firstboot.sh" "$PRESEED_DIR/vcorp-firstboot.service" "$w/overlay/firstboot/"
  cp "$SYSADMIN_PUB_KEY_FILE" "$w/overlay/keys/sysadmin.pub"
  cp "$AUDIT_PUB_KEY_FILE"    "$w/overlay/keys/auditor.pub"

  ( cd "$w/overlay" && find . | cpio -H newc -o --quiet | gzip -9 ) > "$w/extra.gz"
  cat "$w/initrd.gz" "$w/extra.gz" > "$w/initrd.new"

  cat > "$w/isolinux.cfg" <<'EOF'
default auto
prompt 0
timeout 10
label auto
  kernel /install.amd/vmlinuz
  append auto=true priority=critical file=/preseed.cfg vga=788 initrd=/install.amd/initrd.gz --- quiet
EOF

  rm -f "$out"
  xorriso -indev "$src" -outdev "$out" -boot_image any replay \
    -map "$w/initrd.new" /install.amd/initrd.gz \
    -map "$w/isolinux.cfg" /isolinux/isolinux.cfg \
    -overwrite on -commit >/dev/null 2>&1
  log_ok "[$kind] ISO amb preseed: $out"
}

# create_template NAME KIND RAM DISK_MB
create_template() {
  local name="$1" kind="$2" ram="$3" disk="$4"
  local iso="$BUILD_DIR/debian-$kind-preseed.iso"

  if vm_exists "$name"; then
    log_warn "La plantilla $name ja existeix (fes 'make delete_templates' per refer-la)"
    return 0
  fi

  build_iso "$kind"

  log_info "[$name] creant VM"
  vbm createvm --name "$name" --ostype Debian_64 --register --groups "$VM_TEMPLATES_GROUP" >/dev/null
  vbm modifyvm "$name" --memory "$ram" --cpus 2 --vram 16 --graphicscontroller vmsvga \
    --ioapic on --rtcuseutc on --boot1 dvd --boot2 disk --boot3 none --boot4 none \
    --nic1 nat --nictype1 virtio --audio-driver none --usb off
  local d; d="$(vm_dir "$name")"
  vbm createmedium disk --filename "$d/$name.vdi" --size "$disk" --format VDI >/dev/null
  vbm storagectl "$name" --name SATA --add sata --controller IntelAhci
  vbm storageattach "$name" --storagectl SATA --port 0 --device 0 --type hdd --medium "$d/$name.vdi"
  vbm storagectl "$name" --name IDE --add ide
  vbm storageattach "$name" --storagectl IDE --port 0 --device 0 --type dvddrive --medium "$iso"

  log_info "[$name] instal.lant Debian ${DEBIAN_VERSION} (desatès, pot trigar uns minuts)"
  vbm startvm "$name" --type headless >/dev/null
  wait_poweroff "$name" "$TPL_INSTALL_TIMEOUT_MIN"

  log_info "[$name] netejant: sense NAT, sense DVD, arrencada per disc"
  vbm storageattach "$name" --storagectl IDE --port 0 --device 0 --type dvddrive --medium emptydrive
  vbm modifyvm "$name" --nic1 none --boot1 disk --boot2 none
  vbm snapshot "$name" take "$TPL_SNAPSHOT" --description "Plantilla neta per als clons enllacats" >/dev/null
  log_ok "Plantilla $name llesta (snapshot '$TPL_SNAPSHOT')"
}

create_template "$TPL_SERVER_NAME"  server  "$TPL_SERVER_RAM_MB"  "$TPL_SERVER_DISK_MB"
create_template "$TPL_DESKTOP_NAME" desktop "$TPL_DESKTOP_RAM_MB" "$TPL_DESKTOP_DISK_MB"
log_ok "Plantilles creades. Seguent pas: make deploy_equipment"
