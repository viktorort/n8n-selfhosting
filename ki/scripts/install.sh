#!/usr/bin/env bash
# Installiert Ollama und Open WebUI. Mehrfaches Ausführen ist unschädlich.
# Aufruf auf dem Server: bash /opt/ki/scripts/install.sh
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1

# 1. .env anlegen und Schlüssel erzeugen
if [ ! -f .env ]; then
  cp .env.example .env
  chmod 600 .env
fi
if grep -q '^WEBUI_SECRET_KEY=$' .env; then
  sed -i "s|^WEBUI_SECRET_KEY=$|WEBUI_SECRET_KEY=$(openssl rand -hex 32)|" .env
fi
set -a
# shellcheck source=/dev/null
. ./.env
set +a

# 2. Swap als Puffer (Server hat keinen). Nur anlegen, wenn noch keiner da ist.
if [ ! -f /swapfile ]; then
  echo "Lege 4 GB Swap an ..."
  fallocate -l 4G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
  # Swap nur im Notfall nutzen, sonst bremst er alles aus.
  sysctl -w vm.swappiness=10
  echo 'vm.swappiness=10' > /etc/sysctl.d/99-lokale-ki.conf
fi

# 3. Container starten
docker network inspect n8n_default >/dev/null || { echo "Netz n8n_default fehlt"; exit 1; }
docker compose pull
docker compose up -d

# 4. Modelle laden (einmalig, einige GB)
until docker exec ollama ollama list >/dev/null 2>&1; do sleep 2; done
docker exec ollama ollama pull "$MODEL"
docker exec ollama ollama pull "$EMBEDDING_MODEL"

# 5. Probelauf mit Zeitmessung
bash scripts/check.sh
