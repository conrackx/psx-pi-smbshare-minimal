#!/bin/bash
#
# setup.sh — instalación mínima y no interactiva de Samba para OPL/PS2 por cable ethernet.
# Objetivo: configurar todo sin interacción y asignar IP estática 192.168.2.1 a la interfaz cableada.
#
set -euo pipefail

# No ejecutar como root
if [ "$(whoami)" = "root" ]; then
  echo "No ejecutes este script como root. Ejecuta como usuario normal (ej: pi)."
  exit 1
fi

# Detectar interfaz ethernet preferida
detect_eth_iface() {
  # Preferir interfaces con nombres típicos (eth*, en*). Fallback: primera no-loopback no-wlan.
  iface=$(ip -o link show | awk -F': ' '/: e(n|th)[^:]*:/{print $2; exit}')
  if [ -z "$iface" ]; then
    iface=$(ip -o link show | awk -F': ' '!/lo|wl/ {print $2; exit}')
  fi
  echo "${iface:-eth0}"
}

ETH_IFACE="$(detect_eth_iface)"
echo "Interfaz Ethernet detectada: $ETH_IFACE"

# Variables
STATIC_IP="192.168.2.1"
SUBNET_CIDR="192.168.2.1/24"
ALLOWED_NET="192.168.2.0/24"
SHARE_DIR="/share"

# Instalar paquetes mínimos
echo "Actualizando repositorios e instalando paquetes necesarios (samba)..."
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y samba samba-common-bin

# Crear grupo/usuario de servicio (opcional)
if ! getent group smbshare >/dev/null; then
  sudo groupadd --system smbshare || true
fi
if ! id -u smbshare >/dev/null 2>&1; then
  sudo useradd --system --no-create-home --shell /usr/sbin/nologin -g smbshare smbshare || true
fi

# Crear /share y permisos
sudo mkdir -p "$SHARE_DIR"
# Permisos 1777 para compatibilidad OPL; cambiar si montas disco con propietario distinto.
sudo chmod 1777 "$SHARE_DIR"
sudo chown root:smbshare "$SHARE_DIR" || true

# Instalar samba-init.sh en /usr/local/bin (archivo idempotente)
sudo tee /usr/local/bin/samba-init.sh >/dev/null <<'EOF'
#!/bin/bash
set -euo pipefail
SHARE_DIR="/share"
# Escribe smb.conf mínimo orientado a OPL y bind a 192.168.2.1/24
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

# Reiniciar servicios Samba de forma portable
if systemctl list-unit-files | grep -q '^smbd'; then
  sudo systemctl enable smbd nmbd || true
  sudo systemctl restart smbd nmbd || true
else
  sudo service smbd restart || true
  sudo service nmbd restart || true
fi
EOF
sudo chmod 755 /usr/local/bin/samba-init.sh

# Ejecutar inicialización de Samba
sudo /usr/local/bin/samba-init.sh

# Crear y aplicar reglas de firewall mínimas (archivo idempotente)
sudo tee /usr/local/bin/psx-smb-firewall.sh >/dev/null <<'EOF'
#!/bin/bash
set -euo pipefail
IP_NET="192.168.2.0/24"
# Aceptar SMB desde LAN
sudo iptables -C INPUT -p tcp -s $IP_NET --dport 445 -j ACCEPT 2>/dev/null || sudo iptables -I INPUT -p tcp -s $IP_NET --dport 445 -j ACCEPT
sudo iptables -C INPUT -p tcp -s $IP_NET --dport 137:139 -j ACCEPT 2>/dev/null || sudo iptables -I INPUT -p tcp -s $IP_NET --dport 137:139 -j ACCEPT
# Bloquear SMB desde fuera (evita duplicados)
sudo iptables -C INPUT -p tcp --dport 445 -j DROP 2>/dev/null || sudo iptables -A INPUT -p tcp --dport 445 -j DROP
sudo iptables -C INPUT -p tcp --dport 137:139 -j DROP 2>/dev/null || sudo iptables -A INPUT -p tcp --dport 137:139 -j DROP
EOF
sudo chmod 750 /usr/local/bin/psx-smb-firewall.sh
sudo /usr/local/bin/psx-smb-firewall.sh || true

# Crear unidad systemd para asignar IP estática a ETH_IFACE (persistente)
SERVICE_PATH="/etc/systemd/system/psx-eth-ip.service"
sudo tee "$SERVICE_PATH" >/dev/null <<EOF
[Unit]
Description=Assign static IP for PSX SMB share on $ETH_IFACE
After=network-pre.target
Wants=network-pre.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c '/sbin/ip addr add $SUBNET_CIDR dev $ETH_IFACE 2>/dev/null || true'
ExecStart=/bin/sh -c '/sbin/ip link set $ETH_IFACE up 2>/dev/null || true'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

# Recargar systemd y habilitar/arrancar el servicio
sudo systemctl daemon-reload
sudo systemctl enable psx-eth-ip.service
sudo systemctl start psx-eth-ip.service

# Comprobaciones post-instalación
echo "Comprobando IP asignada en $ETH_IFACE:"
ip -o -4 addr show dev "$ETH_IFACE" || true

echo "Samba: estado de smbd (si existe):"
if systemctl list-unit-files | grep -q '^smbd'; then
  sudo systemctl status smbd --no-pager || true
fi

echo
echo "Instalación finalizada. /share está listo en $SHARE_DIR."
echo "Configuración OPL recomendada en la PS2 (si no existe otra red):"
echo "  IP consola: 192.168.2.2"
echo "  Máscara: 255.255.255.0"
echo "  Gateway: 192.168.2.1"
echo "  DNS: 1.1.1.1"
echo "En OPL: SMB Server = 192.168.2.1  , Share = share , Port = 445"