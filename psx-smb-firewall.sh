#!/bin/bash
# Script auxiliar para aplicar reglas iptables mínimas (limitar SMB a 192.168.2.0/24).
set -euo pipefail
IP_NET="192.168.2.0/24"

# Añade reglas si no existen
iptables -C INPUT -p tcp -s $IP_NET --dport 445 -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp -s $IP_NET --dport 445 -j ACCEPT
iptables -C INPUT -p tcp -s $IP_NET --dport 137:139 -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp -s $IP_NET --dport 137:139 -j ACCEPT
iptables -C INPUT -p tcp --dport 445 -j DROP 2>/dev/null || iptables -A INPUT -p tcp --dport 445 -j DROP
iptables -C INPUT -p tcp --dport 137:139 -j DROP 2>/dev/null || iptables -A INPUT -p tcp --dport 137:139 -j DROP

echo "Reglas de iptables aplicadas (SMB limitado a $IP_NET)."