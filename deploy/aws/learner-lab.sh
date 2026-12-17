#!/bin/bash
# =====================================================================
#  Despliegue desde la TERMINAL de AWS Academy Learner Lab
#  (la terminal ya tiene la AWS CLI con las credenciales del laboratorio)
#
#  Uso:
#    bash deploy/aws/learner-lab.sh <fuente-del-codigo>
#
#  <fuente-del-codigo> puede ser:
#    https://github.com/usuario/puno-turismo.git     (repositorio publico)
#    s3://mi-bucket/puno-turismo.tgz                 (archivo subido a S3)
#
#  Variables opcionales:
#    INSTANCE_TYPE=t3.large   MI_IP=200.1.2.3/32 (quien puede abrir el editor n8n)
# =====================================================================
set -euo pipefail

FUENTE="${1:-}"
if [ -z "$FUENTE" ]; then
  echo "Falta la fuente del codigo. Ejemplo:"
  echo "  bash deploy/aws/learner-lab.sh https://github.com/usuario/puno-turismo.git"
  exit 1
fi

export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}"
NOMBRE="puno-turismo"
TIPO="${INSTANCE_TYPE:-t3.large}"
MI_IP="${MI_IP:-0.0.0.0/0}"
LLAVE="vockey"                       # par de llaves que trae Learner Lab
PERFIL="LabInstanceProfile"          # rol que trae Learner Lab (permite leer S3)
DIR="$(cd "$(dirname "$0")" && pwd)"

echo "== Cuenta: $(aws sts get-caller-identity --query Account --output text)  Region: $AWS_DEFAULT_REGION"

# ¿Ya existe una instancia del proyecto?
EXISTE=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=$NOMBRE" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)
if [ -n "$EXISTE" ] && [ "${RECREAR:-0}" != "1" ]; then
  echo "Ya existe la instancia $EXISTE. Encendiendola si estaba apagada..."
  aws ec2 start-instances --instance-ids $EXISTE >/dev/null || true
  aws ec2 wait instance-running --instance-ids $EXISTE
  IP=$(aws ec2 describe-instances --instance-ids $EXISTE --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
  echo "IP publica: $IP"
  echo "Si la IP cambio, entra por SSH y ejecuta: cd ~/puno-turismo && sudo bash deploy/aws/instalar.sh"
  echo "Sitio: https://${IP//./-}.sslip.io"
  echo "(Para crear una nueva desde cero: RECREAR=1 bash deploy/aws/learner-lab.sh $FUENTE)"
  exit 0
fi

# AMI de Amazon Linux 2023
AMI=$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
        --query Parameter.Value --output text 2>/dev/null || true)
if [ -z "$AMI" ] || [ "$AMI" = "None" ]; then
  AMI=$(aws ec2 describe-images --owners amazon \
        --filters "Name=name,Values=al2023-ami-2023*-x86_64" "Name=state,Values=available" \
        --query 'sort_by(Images,&CreationDate)[-1].ImageId' --output text)
fi
echo "== AMI: $AMI"

# Grupo de seguridad
VPC=$(aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text)
SG=$(aws ec2 describe-security-groups --filters "Name=group-name,Values=${NOMBRE}-sg" "Name=vpc-id,Values=$VPC" \
       --query 'SecurityGroups[0].GroupId' --output text 2>/dev/null || true)
if [ -z "$SG" ] || [ "$SG" = "None" ]; then
  SG=$(aws ec2 create-security-group --group-name "${NOMBRE}-sg" --vpc-id "$VPC" \
         --description "Turismo Puno: Liferay + n8n" --query GroupId --output text)
  aws ec2 authorize-security-group-ingress --group-id "$SG" --ip-permissions \
    "IpProtocol=tcp,FromPort=22,ToPort=22,IpRanges=[{CidrIp=0.0.0.0/0,Description=SSH}]" \
    "IpProtocol=tcp,FromPort=80,ToPort=80,IpRanges=[{CidrIp=0.0.0.0/0,Description=HTTP}]" \
    "IpProtocol=tcp,FromPort=443,ToPort=443,IpRanges=[{CidrIp=0.0.0.0/0,Description=HTTPS}]" \
    "IpProtocol=tcp,FromPort=5678,ToPort=5678,IpRanges=[{CidrIp=$MI_IP,Description=n8n-editor}]" >/dev/null
fi
echo "== Security group: $SG"

# User data = instalacion de Docker + descarga del codigo + docker compose up
UD="./.user-data.tmp"   # ruta relativa: funciona con la AWS CLI de Linux y de Windows
cat "$DIR/user-data.sh" > "$UD"
cat >> "$UD" <<EOF

# ---- Descargar el proyecto y levantarlo ----
FUENTE="$FUENTE"
DEST=/home/ec2-user/puno-turismo
mkdir -p "\$DEST"
if [[ "\$FUENTE" == s3://* ]]; then
  aws s3 cp "\$FUENTE" /tmp/puno-turismo.tgz
  tar -xzf /tmp/puno-turismo.tgz -C "\$DEST"
else
  git clone --depth 1 "\$FUENTE" "\$DEST"
fi
chown -R ec2-user:ec2-user "\$DEST"
cd "\$DEST"
bash deploy/aws/instalar.sh > /home/ec2-user/instalacion.log 2>&1
EOF

echo "== Lanzando EC2 $TIPO ..."
ID=$(aws ec2 run-instances \
  --image-id "$AMI" --instance-type "$TIPO" --key-name "$LLAVE" \
  --security-group-ids "$SG" \
  --iam-instance-profile Name="$PERFIL" \
  --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"VolumeSize":30,"VolumeType":"gp3"}}]' \
  --user-data "file://$UD" \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NOMBRE}]" \
  --query 'Instances[0].InstanceId' --output text)
rm -f "$UD"
echo "== Instancia: $ID (esperando a que arranque)"
aws ec2 wait instance-running --instance-ids "$ID"
IP=$(aws ec2 describe-instances --instance-ids "$ID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
DOMINIO="${IP//./-}.sslip.io"

cat <<EOF

=====================================================================
  Instancia lista: $ID   IP publica: $IP

  En 10-15 minutos estara todo arriba (Docker, Liferay, n8n):
    Sitio web (Liferay):  https://$DOMINIO
    Editor n8n:           http://$IP:5678
    Webhook del chatbot:  https://$DOMINIO/webhook/puno-chat

  Probar el chatbot desde esta terminal:
    curl -s -X POST https://$DOMINIO/webhook/puno-chat \\
      -H 'Content-Type: application/json' -d '{"message":"hola, que hay en los uros?"}'

  Ver el avance (SSH con la llave labsuser.pem de "AWS Details"):
    ssh -i labsuser.pem ec2-user@$IP 'cd ~/puno-turismo && sudo docker compose ps'
=====================================================================
EOF
