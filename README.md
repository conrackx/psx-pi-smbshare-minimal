# psx-pi-smbshare-minimal

Repositorio minimalista para exponer un recurso SMB en `/share` desde una Raspberry Pi, orientado exclusivamente a uso con Open PS2 Loader (OPL) por cable Ethernet.

Características:
- Instalación no interactiva.
- Asigna IP estática 192.168.2.1 en la interfaz Ethernet detectada.
- Configura Samba con compatibilidad SMB1/NT1 requerida por OPL.
- Limita acceso SMB a la red 192.168.2.0/24 mediante iptables.
- No instala ni configura Wi‑Fi ni automount.

Archivos incluidos:
- `setup.sh` — script principal (no interactivo). Ejecutar como usuario normal (NO root).
- `samba-init.sh` — crea/actualiza `/etc/samba/smb.conf` y reinicia Samba.
- `psx-smb-firewall.sh` — aplica reglas iptables para limitar SMB.
- `psx-eth-ip.service` — unidad systemd (generada por `setup.sh`) para persistir la IP estática.
- `LICENSE` — MIT

Uso rápido:
1. Copia los archivos a la Raspberry Pi (en la raíz del repositorio local).
2. Haz ejecutable el script:
   ```
   chmod +x setup.sh
   ```
3. Ejecuta como usuario normal (no root):
   ```
   ./setup.sh
   ```
4. En la PS2/OPL, configura la red (si no hay otra red) como:
   - IP consola: 192.168.2.2
   - Máscara: 255.255.255.0
   - Gateway: 192.168.2.1
   - DNS: 1.1.1.1
   - En OPL: SMB Server = 192.168.2.1, Share = share, Port = 445

Notas de seguridad:
- El repositorio habilita SMB1 para compatibilidad con OPL: eso implica riesgos si la Pi se conecta a redes no seguras. El script aplica reglas iptables para limitar SMB a 192.168.2.0/24, pero revisa la configuración si conectas la Pi a otras redes.
- Si vas a compartir un disco externo, lo ideal es montarlo en `/share` vía `/etc/fstab` para evitar conflictos con el automount del entorno de escritorio.