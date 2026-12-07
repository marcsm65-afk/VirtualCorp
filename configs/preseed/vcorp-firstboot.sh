#!/bin/bash
# Primer arrencada d'un clon: hostname = numero de serie DMI (el posa deploy_equipment.sh),
# claus SSH de host noves. Despres es marca com fet i no torna a executar-se.
set -u

DONE=/var/lib/vcorp-firstboot.done
[ -e "$DONE" ] && exit 0

serial="$(cat /sys/class/dmi/id/product_serial 2>/dev/null || true)"
name="$(echo "$serial" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9\n-' '-' | sed 's/^-*//; s/-*$//')"
# Si es la plantilla (serial de VirtualBox per defecte o buit) no canviem res
case "$name" in ""|0|"not-specified"|"none") name="" ;; esac

if [ -n "$name" ]; then
  # Sense hostnamectl: el servei corre abans de D-Bus i fallaria.
  # S'escriu el fitxer (persistent) i s'aplica al nucli (immediat).
  echo "$name" > /etc/hostname
  hostname "$name"
  if grep -q '^127.0.1.1' /etc/hosts; then
    sed -i "s/^127.0.1.1.*/127.0.1.1\t$name/" /etc/hosts
  else
    printf '127.0.1.1\t%s\n' "$name" >> /etc/hosts
  fi
fi

ssh-keygen -A
systemd-machine-id-setup 2>/dev/null || true

touch "$DONE"
