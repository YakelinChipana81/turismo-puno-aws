#!/bin/bash
# =====================================================================
#  Restaurar un backup del portal Turismo Puno (DENTRO de la EC2)
#
#  Uso:   sudo bash deploy/aws/restaurar.sh            -> lista los backups
#         sudo bash deploy/aws/restaurar.sh 2026-12-17_0300
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/../.."
BUCKET="${BACKUP_BUCKET:-puno-turismo-125389507342}"

if [ -z "${1:-}" ]; then
  echo "Backups disponibles en s3://$BUCKET/backups/:"
  aws s3 ls "s3://$BUCKET/backups/" | awk '{print "  " $2}' | tr -d /
  echo "Uso: sudo bash deploy/aws/restaurar.sh <fecha>"
  exit 0
fi

FECHA="$1"
DIR=/home/ec2-user/backups/restaurar-$FECHA
mkdir -p "$DIR"
aws s3 cp "s3://$BUCKET/backups/$FECHA/" "$DIR/" --recursive --only-show-errors
echo "Descargado el backup $FECHA en $DIR"

read -r -p "Esto REEMPLAZA los datos actuales de Liferay y n8n. ¿Continuar? (si/no): " ok
[ "$ok" = "si" ] || { echo "Cancelado."; exit 1; }

# 1) Base de datos de Liferay
docker compose stop liferay
docker compose exec -T db pg_restore -U liferay -d lportal --clean --if-exists < "$DIR/lportal.dump"

# 2) Documentos de Liferay
if [ -f "$DIR/liferay-documentos.tgz" ]; then
  docker compose run --rm --no-deps -T --entrypoint sh liferay -c "rm -rf /opt/liferay/data/document_library && tar xzf - -C /opt/liferay/data" < "$DIR/liferay-documentos.tgz"
fi

# 3) n8n
docker compose stop n8n
docker compose run --rm --no-deps -T --entrypoint sh n8n -c "tar xzf - -C /home/node/.n8n" < "$DIR/n8n-datos.tgz"

docker compose up -d
echo "Restauración terminada. Liferay tarda unos minutos en volver a arrancar."
