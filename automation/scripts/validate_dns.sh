#!/usr/bin/env bash
# Prova BIND9: zones directes i inversa amb dig des de dns01 i resolucio des d'un client de cada
# segment (els inicia d'un en un i els torna a aturar).
# Us: validate_dns.sh [--servidor] [VM...]   (--servidor: sense clients)
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PLAN="$ROOT/configs/address-plan.tsv"
KEY="${SSH_PRIVATE_KEY_DIR:-$HOME/.ssh}/vcorp_sysadmin"
DNS="${DNS_IP:-10.24.0.137}"; D="${DELEGACIO:-marcsanchezfp24}"; DHCP_IP="${DHCP_IP:-10.24.0.136}"
SSH=(ssh -n -i "$KEY" -o BatchMode=yes -o ConnectTimeout=10 -o LogLevel=ERROR
  -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
  -o "ProxyCommand=ssh -i $KEY -o BatchMode=yes -p 2200 -W %h:%p sysadmin@127.0.0.1")
fail=0
check() { if [ "$2" = "$3" ]; then echo "[ OK ] $1 -> $2"; else echo "[FAIL] $1 -> '$2' (esperava '$3')"; fail=1; fi; }
plan_ip() { awk -F'\t' -v n="$1" '$1==n{print $3}' "$PLAN"; }
q() { "${SSH[@]}" "root@$DNS" "dig +short +time=3 @$DNS $*" | xargs; }

echo "== Zones (SOA i NS)"
for z in "$D.com" "$D.lan" "planta00.$D.lan" "planta01.$D.lan" "planta02.$D.lan" "planta03.$D.lan"; do
  check "NS $z" "$(q "$z" NS)" "ns1.$D.lan."
  aa="$("${SSH[@]}" "root@$DNS" "dig +norecurse @$DNS $z SOA" | grep -cE '^;; flags:.* aa')"; check "SOA autoritatiu $z" "$aa" 1
done
echo "== Registres A"
check "websrv.$D.com" "$(q "websrv.$D.com")" "$(plan_ip websrv)"
for h in pve01 dhcp01 dns01 dbsrv infosrv websrv printer0 printer1 printer2 printer3; do check "$h.$D.lan" "$(q "$h.$D.lan")" "$(plan_ip "$h")"; done
for n in 0 1 2 3; do check "printer.planta0$n.$D.lan" "$(q "printer.planta0$n.$D.lan")" "$(plan_ip "printer$n")"; done
check "expo1.planta00.$D.lan" "$(q "expo1.planta00.$D.lan")" "$(plan_ip expo1)"
echo "== Zona inversa (24.10.in-addr.arpa)"
check "NS 24.10.in-addr.arpa" "$(q 24.10.in-addr.arpa NS)" "ns1.$D.lan."
for h in pve01 dhcp01 dns01 dbsrv infosrv websrv printer0 printer1 printer2 printer3 expo1; do
  ip="$(plan_ip "$h")"; want="$h.$D.lan."; case $h in expo*) want="$h.planta00.$D.lan.";; esac
  check "PTR $ip" "$(q -x "$ip")" "$want"
done
check "PTR 10.24.0.225" "$(q -x 10.24.0.225)" "mikrotik0.$D.lan."
echo "== TCP, inexistent, extern i transferencia"
check "TCP websrv.$D.com" "$(q "+tcp websrv.$D.com")" "$(plan_ip websrv)"
check "noexisteix.$D.lan" "$("${SSH[@]}" "root@$DNS" "dig @$DNS noexisteix.$D.lan" | grep -oE 'status: [A-Z]+')" "status: NXDOMAIN"
ext="$(q example.com)"; [ -n "$ext" ] && echo "[ OK ] example.com -> $ext" || { echo "[FAIL] example.com no resol"; fail=1; }
check "AXFR $D.lan" "$("${SSH[@]}" "root@$DNS" "dig @$DNS $D.lan AXFR" | grep -c 'Transfer failed')" 1
[ "${1:-}" = --servidor ] && exit $fail

[ $# -gt 0 ] && vms=("$@") || vms=(websrv dbsrv printer0 pc-pl1-01 pc-pl2-01 pc-pl3-01 pc-direccio-01)
state() { VBoxManage showvminfo "$1" --machinereadable | sed -n 's/^VMState="\(.*\)"$/\1/p'; }
declare -A FLOOR=([dmz]=0 [privada]=0 [pl0]=0 [pl1]=1 [pl2]=2 [pl3]=3 [pl3_direccio]=3)
echo "== Clients"
for vm in "${vms[@]}"; do
  IFS=$'\t' read -r _ net want mac _ < <(awk -F'\t' -v n="$vm" '$1==n' "$PLAN"); n="${FLOOR[$net]}"
  was="$(state "$vm")"; t0="$("${SSH[@]}" "root@$DHCP_IP" date +%s)"; [ "$was" = running ] && t0=0 || VBoxManage startvm "$vm" --type headless >/dev/null
  out=""
  for _ in $(seq 1 50); do
    ip="$("${SSH[@]}" "root@$DHCP_IP" 'cat /var/lib/kea/kea-leases4.csv*' | awk -F, -v m="$mac" -v t="$t0" '$2==m&&$10==0&&$4>0&&$5-$4>=t{ip=$1}END{print ip}')"
    [ -n "$ip" ] && out="$("${SSH[@]}" "sysadmin@$ip" "r(){ getent ahostsv4 \$1 | awk 'NR==1{print \$1}'; }; echo \$(awk '/^nameserver/{print \$2}' /etc/resolv.conf | xargs) \$(r dbsrv.$D.lan) \$(r printer.planta0$n.$D.lan) \$(r websrv.$D.com) \$([ -n \"\$(r example.com)\" ] && echo extern-ok)" 2>/dev/null)" && [ -n "$out" ] && break
    sleep 5
  done
  check "$vm ($net) dns, dbsrv, printer planta $n, websrv, extern" "$out" "$DNS $(plan_ip dbsrv) $(plan_ip "printer$n") $(plan_ip websrv) extern-ok"
  if [ "$was" != running ]; then VBoxManage controlvm "$vm" acpipowerbutton >/dev/null 2>&1; for _ in $(seq 1 60); do [ "$(state "$vm")" = poweroff ] && break; sleep 2; done; fi
done
exit $fail
