#!/bin/bash
# User data para EC2 (Amazon Linux 2023): instala Docker + Docker Compose y crea swap.
# Pegalo en "Advanced details > User data" al lanzar la instancia.
set -eux

dnf update -y
dnf install -y docker git tar
systemctl enable --now docker
usermod -aG docker ec2-user

# Plugin Docker Compose v2
mkdir -p /usr/local/lib/docker/cli-plugins
curl -fsSL "https://github.com/docker/compose/releases/download/v2.29.7/docker-compose-linux-$(uname -m)" \
  -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

# Swap de 4 GB (Liferay + Elasticsearch consumen bastante RAM)
if [ ! -f /swapfile ]; then
  fallocate -l 4G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap defaults 0 0' >> /etc/fstab
fi

# Elasticsearch (embebido en Liferay) necesita esto
sysctl -w vm.max_map_count=262144
echo 'vm.max_map_count=262144' > /etc/sysctl.d/99-elasticsearch.conf

echo "LISTO" > /home/ec2-user/docker-listo.txt
