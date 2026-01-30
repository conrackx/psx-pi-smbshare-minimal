#!/bin/bash
#
# samba-init.sh — archivo de inicialización/actualización de Samba (mínimo, idempotente).
# Diseñado para instalarse en /usr/local/bin/samba-init.sh y ser llamado por setup.sh.
set -euo pipefail

SHARE_DIR="/share"
if [ ! -d "$SHARE_DIR" ]; then
  sudo mkdir -p "$SHARE_DIR"
  sudo chmod 1777 "$SHARE_DIR"
  sudo chown root:smbshare "$SHARE_DIR" || true
fi

sudo tee /etc/samba/smb.conf >/dev/null <<'CONF'
[global]
  server role = standalone server
  server min protocol = NT1
  map to guest = Bad User
  workgroup = WORKGROUP
  security = user
  interfaces = 192.168.2.1/24
  bind interfaces only = Yes
  log file = /var/log/samba/log.%m
  max log size = 1000

[share]
  comment = PSX SMB Share (OPL)
  path = /share
  browsable = yes
  read only = no
  guest ok = yes
  create mask = 0777
  directory mask = 0777
  public = yes
  force user = root
CONF

if systemctl list-unit-files | grep -q '^smbd'; then
  sudo systemctl enable smbd nmbd || true
  sudo systemctl restart smbd nmbd || true
else
  sudo service smbd restart || true
  sudo service nmbd restart || true
fi

echo "smb.conf actualizado y servicios Samba reiniciados."