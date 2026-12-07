#!/usr/bin/env bash
# Desa a ~/.ssh/known_hosts les claus de host dels routers.
# Cal despres de cada redesplegament: Ansible treballa amb host_key_checking = True.
set -euo pipefail
KEY="${SSH_PRIVATE_KEY_DIR:-$HOME/.ssh}/vcorp_sysadmin"
KH="$HOME/.ssh/known_hosts"
JUMP_PORT="${JUMP_PORT:-2200}"

ssh-keygen -f "$KH" -R "[127.0.0.1]:$JUMP_PORT" >/dev/null 2>&1 || true
for _ in $(seq 1 30); do
  keys="$(ssh-keyscan -p "$JUMP_PORT" 127.0.0.1 2>/dev/null || true)"
  [ -n "$keys" ] && break
  sleep 3
done
[ -n "${keys:-}" ] || { echo "mikrotik0 no respon a 127.0.0.1:$JUMP_PORT" >&2; exit 1; }
printf '%s\n' "$keys" >> "$KH"
echo "mikrotik0: clau desada"

for ip in "$@"; do
  ssh-keygen -f "$KH" -R "$ip" >/dev/null 2>&1 || true
  for _ in $(seq 1 20); do
    if ssh -n -i "$KEY" -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new \
      -o "ProxyCommand=ssh -i $KEY -o BatchMode=yes -p $JUMP_PORT -W %h:%p sysadmin@127.0.0.1" \
      "sysadmin@$ip" '/system identity print' >/dev/null 2>&1; then echo "$ip: clau desada"; continue 2; fi
    sleep 3
  done
  echo "$ip no respon" >&2; exit 1
done
