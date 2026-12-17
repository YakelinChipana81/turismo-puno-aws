#!/bin/bash
# =====================================================================
#  Backup del portal Turismo Puno (se ejecuta DENTRO de la EC2)
#  Copia: base de datos de Liferay (PostgreSQL), archivos de Liferay,
#  datos y flujos de n8n, y el .env. Lo sube a Amazon S3.
#
#  Uso:   sudo bash deploy/aws/backup.sh
#  Programado: todos los días a las 03:00 (ver instalar-backup.sh)
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/../.."

BUCKET="${BACKUP_BUCKET:-puno-turismo-125389507342}"
CONSERVAR_LOCAL=7      # copias que se guardan en la EC2
CONSERVAR_S3=30        # copias que se guardan en S3
FECHA=$(TZ=America/Lima date +%Y-%m-%d_%H%M)
DIR=/home/ec2-user/backups/$FECHA
mkdir -p "$DIR"

echo "[$FECHA] Inicio del backup"

# 1) Base de datos de Liferay
docker compose exec -T db pg_dump -U liferay -Fc lportal > "$DIR/lportal.dump"
echo "  - PostgreSQL: $(du -h "$DIR/lportal.dump" | cut -f1)"

# 2) Archivos de Liferay (biblioteca de documentos)
if docker compose exec -T liferay test -d /opt/liferay/data/document_library; then
  docker compose exec -T liferay tar czf - -C /opt/liferay/data document_library > "$DIR/liferay-documentos.tgz"
  echo "  - Documentos de Liferay: $(du -h "$DIR/liferay-documentos.tgz" | cut -f1)"
fi

# 3) n8n: carpeta de datos completa + flujos exportados en JSON (legibles)
docker compose exec -T n8n tar czf - -C /home/node/.n8n . > "$DIR/n8n-datos.tgz"
docker compose exec -T n8n n8n export:workflow --all --output=/tmp/flujos.json >/dev/null 2>&1 \
  && docker compose exec -T n8n cat /tmp/flujos.json > "$DIR/n8n-flujos.json"
echo "  - n8n: $(du -h "$DIR/n8n-datos.tgz" | cut -f1)"

# 4) Configuración (incluye claves: el bucket es privado)
cp .env "$DIR/env.txt"
cp docker-compose.yml "$DIR/"

# 5) Subir a S3
aws s3 cp "$DIR" "s3://$BUCKET/backups/$FECHA/" --recursive --only-show-errors
echo "  - Subido a s3://$BUCKET/backups/$FECHA/"

# 6) Limpiar copias antiguas
ls -1d /home/ec2-user/backups/*/ | sort | head -n -$CONSERVAR_LOCAL | xargs -r rm -rf
aws s3 ls "s3://$BUCKET/backups/" | awk '{print $2}' | sort | head -n -$CONSERVAR_S3 | while read -r viejo; do
  aws s3 rm "s3://$BUCKET/backups/$viejo" --recursive --only-show-errors
done

echo "[$FECHA] Backup terminado"
