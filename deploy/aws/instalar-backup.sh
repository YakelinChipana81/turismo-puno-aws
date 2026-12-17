#!/bin/bash
# Programa el backup diario (03:00, hora de Lima) con un temporizador de systemd.
# Uso (dentro de la EC2):  sudo bash deploy/aws/instalar-backup.sh
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"

cat > /etc/systemd/system/puno-backup.service <<EOF
[Unit]
Description=Backup del portal Turismo Puno a Amazon S3
After=docker.service

[Service]
Type=oneshot
WorkingDirectory=$RAIZ
ExecStart=/bin/bash $RAIZ/deploy/aws/backup.sh
StandardOutput=append:/var/log/puno-backup.log
StandardError=append:/var/log/puno-backup.log
EOF

cat > /etc/systemd/system/puno-backup.timer <<EOF
[Unit]
Description=Backup diario del portal Turismo Puno

[Timer]
OnCalendar=*-*-* 08:00:00 UTC
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now puno-backup.timer
systemctl list-timers puno-backup.timer --no-pager
echo "Backup diario programado. Registro: /var/log/puno-backup.log"
