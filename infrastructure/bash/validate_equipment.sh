#!/usr/bin/env bash
# make validate_equipment
# Comprova des de VirtualBox: VMs existents, en marxa, xarxes correctes i cap NAT.
_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$_HERE/equipment_lib.sh"
# shellcheck disable=SC1091
source "$_HERE/equipment.conf.sh"
set +e

total_fail=0
check_vm() {
  local name="$1" net="$2" info fail=0
  if ! vm_exists "$name"; then log_err "$name: no existeix"; fail=1; return; fi
  info="$(vbm showvminfo "$name" --machinereadable)"
  # Encendre-la no es un requisit: hi ha equips que es creen apagats per estalviar RAM
  [ "$(vm_state "$name")" = "running" ] || log_warn "$name: creada pero apagada"
  echo "$info" | grep -q "^nic1=\"intnet\"" || { log_err "$name: nic1 no es intnet"; fail=1; }
  echo "$info" | grep -q "^intnet1=\"$net\"" || { log_err "$name: xarxa interna no es '$net'"; fail=1; }
  echo "$info" | grep -Eq '^nic[0-9]+="nat"' && { log_err "$name: te NAT (prohibit)"; fail=1; }
  # Clon enllacat: el disc ha de ser un disc diferencial que penja de la plantilla
  if [ "${3:-}" = clone ]; then
    local disk parent
    disk="$(echo "$info" | sed -n 's/^"SATA-0-0"="\(.*\)"$/\1/p')"
    parent="$(vbm showmediuminfo disk "$disk" 2>/dev/null | sed -n 's/^Parent UUID: *//p')"
    { [ -n "$parent" ] && [ "$parent" != base ]; } || { log_err "$name: no es un clon enllacat"; fail=1; }
  fi
  [ "$fail" = 0 ] && log_ok "$name -> $net"
  [ "$fail" = 0 ] || total_fail=1
}

for row in "${EQUIPMENT[@]}"; do
  IFS='|' read -r n _k net _r _c <<<"$row"
  check_vm "$n" "$net" clone
done
check_vm "$PVE_VM_NAME" "$PVE_NET"
vbm showvminfo "$PVE_VM_NAME" --machinereadable 2>/dev/null | grep -q '^nested-hw-virt="on"' \
  && log_ok "$PVE_VM_NAME: virtualitzacio niuada activa" || { log_err "$PVE_VM_NAME: nested-hw-virt no actiu"; total_fail=1; }
# Nomes router0 (mikrotik0) pot tenir NAT
for vm in $(vbm list vms | sed -n 's/^"\(.*\)" {.*/\1/p'); do
  [ "$vm" = mikrotik0 ] && continue
  vbm showvminfo "$vm" --machinereadable | grep -Eq '^nic[0-9]+="nat"' && { log_err "$vm te una interficie NAT"; total_fail=1; }
done
log_ok "Cap maquina te NAT excepte mikrotik0"

echo
log_info "Proves de xarxa (a ma): entra a mikrotik0 i fes /ip dhcp-server lease print"
log_info "i  ssh -J admin@<mikrotik0> sysadmin@<ip-clon>  /  ping 10.24.0.133 (pve01)"
exit "$total_fail"
