#!/bin/sh
# S'executa dins de l'instal.lador (preseed/late_command). /target es el sistema nou.
# Els fitxers /keys i /firstboot venen dins de l'initrd (els afegeix create_templates.sh).
set -e

H=/target/home/sysadmin
mkdir -p "$H/.ssh"
cat /keys/*.pub > "$H/.ssh/authorized_keys"
chmod 700 "$H/.ssh"
chmod 600 "$H/.ssh/authorized_keys"
in-target chown -R sysadmin:sysadmin /home/sysadmin/.ssh

echo 'sysadmin ALL=(ALL) NOPASSWD:ALL' > /target/etc/sudoers.d/sysadmin
chmod 440 /target/etc/sudoers.d/sysadmin

# Servei que dona identitat unica a cada clon al primer arrencada
cp /firstboot/vcorp-firstboot.sh /target/usr/local/sbin/vcorp-firstboot.sh
chmod 755 /target/usr/local/sbin/vcorp-firstboot.sh
cp /firstboot/vcorp-firstboot.service /target/etc/systemd/system/vcorp-firstboot.service
in-target systemctl enable vcorp-firstboot.service

# Plantilla neta: sense claus de host ni machine-id (es regeneren als clons)
rm -f /target/etc/ssh/ssh_host_*
: > /target/etc/machine-id
rm -f /target/var/lib/dbus/machine-id
