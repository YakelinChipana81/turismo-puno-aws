#!/bin/bash
# Se ejecuta DENTRO de la instancia EC2. Genera .env y levanta todo con Docker Compose.
# Se puede volver a ejecutar: conserva los secretos y actualiza el dominio si cambio la IP publica.
set -euo pipefail
cd "$(dirname "$0")/../.."

# IP publica actual (IMDSv2)
TOKEN=$(curl -fsS -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
IP=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4)
DOMINIO="${IP//./-}.sslip.io"

if [ ! -f .env ]; then
  cp .env.example .env
  sed -i "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$(openssl rand -hex 16)|" .env
  sed -i "s|^N8N_ENCRYPTION_KEY=.*|N8N_ENCRYPTION_KEY=$(openssl rand -hex 24)|" .env
fi

sed -i "s|^SITE_ADDRESS=.*|SITE_ADDRESS=${DOMINIO}|" .env
sed -i "s|^PUBLIC_URL=.*|PUBLIC_URL=https://${DOMINIO}|" .env
sed -i "s|^N8N_HOST=.*|N8N_HOST=${DOMINIO}|" .env
sed -i "s|^LIFERAY_PROTOCOL=.*|LIFERAY_PROTOCOL=https|" .env

docker compose pull --quiet
docker compose up -d

echo ""
echo "=============================================================="
echo " Sitio (Liferay):   https://${DOMINIO}"
echo " Editor n8n:        http://${IP}:5678"
echo " Webhook chatbot:   https://${DOMINIO}/webhook/puno-chat"
echo ""
echo " Liferay tarda 5-10 minutos en arrancar la primera vez."
echo " Ver progreso:  docker compose logs -f liferay"
echo "=============================================================="
