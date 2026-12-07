#!/usr/bin/env bash
# Prova el DHCP amb equips reals, un darrere l'altre: inicia la VM, llegeix el
# lease a Kea, comprova el que ha rebut el client, renova i atura la VM.
# Us: validate_dhcp.sh [VM...]   (per defecte, totes les del pla amb reserva o pool)
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PLAN="$ROOT/configs/address-plan.tsv"
KEY="${SSH_PRIVATE_KEY_DIR:-$HOME/.ssh}/vcorp_sysadmin"
DHCP_IP="${DHCP_IP:-10.24.0.136}"; DNS_IP="${DNS_IP:-10.24.0.137}"
SSH=(ssh -n -i "$KEY" -o BatchMode=yes -o ConnectTimeout=10 -o LogLevel=ERROR
  -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
  -o "ProxyCommand=ssh -i $KEY -o BatchMode=yes -p 2200 -W %h:%p sysadmin@127.0.0.1")
state() { VBoxManage showvminfo "$1" --machinereadable | sed -n 's/^VMState="\(.*\)"$/\1/p'; }
lease() { # MAC EPOCH -> IP del lease actiu concedit despres d'EPOCH
  "${SSH[@]}" "root@$DHCP_IP" "cat /var/lib/kea/kea-leases4.csv*" 2>/dev/null |
    awk -F, -v m="$1" -v t="$2" '$2 == m && $10 == 0 && $4 > 0 && $5 - $4 >= t { c = $5 - $4; if (c >= best) { best = c; ip = $1 } } END { print ip }'
}
# Xarxa: prefix del pool, passarel.la
declare -A GW=([dmz]=10.24.0.193 [privada]=10.24.0.129 [pl0]=10.24.0.1 [pl1]=10.24.1.1 [pl2]=10.24.2.1 [pl3]=10.24.3.1 [pl3_direccio]=10.24.3.129)
declare -A LEN=([dmz]=27 [privada]=26 [pl0]=25 [pl1]=24 [pl2]=24 [pl3]=25 [pl3_direccio]=25)
declare -A POOL=([dmz]="10.24.0 210 222" [privada]="10.24.0 150 190" [pl0]="10.24.0 70 126" [pl1]="10.24.1 100 254" [pl2]="10.24.2 100 254" [pl3]="10.24.3 70 126" [pl3_direccio]="10.24.3 150 254")

[ $# -gt 0 ] || mapfile -t vms < <(awk -F'\t' '($5=="reserva"||$5=="pool")&&$4!="-"{print $1}' "$PLAN")
[ $# -gt 0 ] && vms=("$@")
fail=0
for vm in "${vms[@]}"; do
  IFS=$'\t' read -r _ net want mac kind _ < <(awk -F'\t' -v n="$vm" '$1==n' "$PLAN")
  was="$(state "$vm")"; t0="$("${SSH[@]}" "root@$DHCP_IP" date +%s)"
  if [ "$was" = running ]; then t0=0; else VBoxManage startvm "$vm" --type headless >/dev/null; fi
  ip=""; for _ in $(seq 1 50); do ip="$(lease "$mac" "$t0")"; [ -n "$ip" ] && break; sleep 5; done
  ok=1; msg=""
  if [ -z "$ip" ]; then ok=0; msg="sense lease"
  else
    read -r p a b <<<"${POOL[$net]}"
    if [ "$kind" = reserva ]; then [ "$ip" = "$want" ] || { ok=0; msg+=" esperava $want;"; }
    else [ "${ip%.*}" = "$p" ] && [ "${ip##*.}" -ge "$a" ] && [ "${ip##*.}" -le "$b" ] || { ok=0; msg+=" fora del pool;"; }; fi
    out=""; for _ in $(seq 1 40); do out="$("${SSH[@]}" "sysadmin@$ip" 'echo "host=$(hostname) cidr=$(ip -4 -o a show scope global | awk "{print \$4}" | head -1) gw=$(ip r show default | awk "{print \$3}" | head -1) dns=$(awk "/^nameserver/{print \$2}" /etc/resolv.conf | xargs | tr " " ,)"' 2>/dev/null)" && [ -n "$out" ] && break; sleep 5; done
    for e in "cidr=$ip/${LEN[$net]}" "gw=${GW[$net]}" "dns=$DNS_IP"; do [[ " $out " == *" $e "* ]] || { ok=0; msg+=" falta $e;"; }; done
    msg="$out$msg"
    # Renovacio: ha de conservar la mateixa adreca
    "${SSH[@]}" "sysadmin@$ip" 'if command -v nmcli >/dev/null; then sudo nmcli device reapply enp0s3; else sudo dhcpcd -n enp0s3; fi' >/dev/null 2>&1
    sleep 4; ip2="$(lease "$mac" "$t0")"; [ "$ip2" = "$ip" ] && "${SSH[@]}" "sysadmin@$ip" true 2>/dev/null && msg+=" renova=igual" || { ok=0; msg+=" despres de renovar: $ip2"; }
  fi
  [ $ok = 1 ] && echo "[ OK ] $vm ($net, $kind) $msg" || { echo "[FAIL] $vm ($net, $kind) $msg"; fail=1; }
  if [ "$was" != running ]; then
    VBoxManage controlvm "$vm" acpipowerbutton >/dev/null 2>&1
    for _ in $(seq 1 60); do [ "$(state "$vm")" = poweroff ] && break; sleep 2; done
  fi
done
exit $fail
