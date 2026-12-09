#!/usr/bin/env bash
# Aktualisiert n8n auf die Version in .env (N8N_VERSION).
# Ablauf: Backup -> Images ziehen -> neu starten -> Health-Check.
# Aufruf als root: bash /opt/n8n/scripts/update.sh
set -euo pipefail

N8N_DIR="${N8N_DIR:-/opt/n8n}"
cd "$N8N_DIR"

target=$(grep -E '^N8N_VERSION=' .env | cut -d= -f2)
echo "Zielversion: $target"

bash "$(dirname "$0")/backup.sh"

# n8n und Runner müssen dieselbe Version haben.
docker pull "n8nio/n8n:$target"
docker pull "n8nio/runners:$target"
docker compose up -d

echo "Warte auf n8n ..."
for _ in $(seq 1 60); do
  if curl -fs http://127.0.0.1:5678/healthz >/dev/null 2>&1; then
    echo "n8n antwortet."
    docker exec n8n n8n --version | tail -1
    exit 0
  fi
  sleep 5
done

echo "FEHLER: n8n antwortet nicht. Logs prüfen: docker logs --tail 100 n8n" >&2
echo "Rollback: alten Tag in .env eintragen und 'docker compose up -d' ausführen," >&2
echo "oder das Backup zurückkopieren (siehe docs/UPDATE.md)." >&2
exit 1
