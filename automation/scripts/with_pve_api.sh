#!/usr/bin/env bash
# Executa una ordre amb acces a l'API de pve01 (TF_VAR_proxmox_endpoint).
#   - Si el tunel WireGuard esta actiu, hi va directament.
#   - Si no, obre un tunel SSH temporal a traves de mikrotik0.
# Us: with_pve_api.sh ORDRE [ARGUMENTS...]
set -euo pipefail
PVE_IP="${PVE_IP:-10.24.0.133}"
KEY="${SSH_PRIVATE_KEY_DIR:-$HOME/.ssh}/vcorp_sysadmin"

if timeout 3 bash -c "</dev/tcp/$PVE_IP/8006" 2>/dev/null; then
  echo "API de Proxmox pel tunel WireGuard" >&2
  export TF_VAR_proxmox_endpoint="https://$PVE_IP:8006/"
  exec "$@"
fi

PORT="${PVE_LOCAL_PORT:-18006}"
echo "WireGuard no actiu: API de Proxmox per un tunel SSH (127.0.0.1:$PORT)" >&2
ssh -N -i "$KEY" -o BatchMode=yes -o ExitOnForwardFailure=yes -p 2200 \
  -L "127.0.0.1:$PORT:$PVE_IP:8006" sysadmin@127.0.0.1 &
tunnel=$!
trap 'kill "$tunnel" 2>/dev/null || true' EXIT
for _ in $(seq 1 60); do
  curl -sk -o /dev/null --max-time 3 "https://127.0.0.1:$PORT/" && break
  kill -0 "$tunnel" 2>/dev/null || { echo "El tunel SSH ha fallat" >&2; exit 1; }
  sleep 3
done
export TF_VAR_proxmox_endpoint="https://127.0.0.1:$PORT/"
"$@"
