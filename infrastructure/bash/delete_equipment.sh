#!/usr/bin/env bash
# make delete_equipment  -> esborra clons i pve01 (no toca les plantilles ni els routers)
# make delete_templates  -> (DELETE_TEMPLATES=1) esborra tambe les plantilles
_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$_HERE/equipment_lib.sh"
# shellcheck disable=SC1091
source "$_HERE/equipment.conf.sh"
set +e

del() {
  local n="$1"
  vm_exists "$n" || return 0
  [ "$(vm_state "$n")" = "running" ] && vbm controlvm "$n" poweroff >/dev/null 2>&1 && sleep 3
  vbm unregistervm "$n" --delete >/dev/null 2>&1 && log_ok "Esborrat $n" || log_warn "No s'ha pogut esborrar $n"
}

if [ "${DELETE_TEMPLATES:-0}" != "1" ]; then
  for row in "${EQUIPMENT[@]}"; do IFS='|' read -r n _ <<<"$row"; del "$n"; done
  del "$PVE_VM_NAME"
else
  # Primer els clons (depenen dels snapshots de les plantilles)
  for row in "${EQUIPMENT[@]}"; do IFS='|' read -r n _ <<<"$row"; del "$n"; done
  del "$PVE_VM_NAME"
  for t in "$TPL_SERVER_NAME" "$TPL_DESKTOP_NAME"; do
    vm_exists "$t" && vbm snapshot "$t" delete "$TPL_SNAPSHOT" >/dev/null 2>&1
    del "$t"
  done
fi
