#!/usr/bin/env bash
# Sichert Compose-Datei, .env und das n8n-Datenverzeichnis.
# Stoppt n8n kurz, damit die SQLite-Datei konsistent kopiert wird.
# Aufruf als root: bash /opt/n8n/scripts/backup.sh
# Anpassbar über Umgebungsvariablen: N8N_DIR, BACKUP_DIR, KEEP
set -euo pipefail

N8N_DIR="${N8N_DIR:-/opt/n8n}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/n8n}"
KEEP="${KEEP:-7}"
DEST="$BACKUP_DIR/n8n-$(date +%Y%m%d-%H%M%S)"

mkdir -p "$DEST"
cd "$N8N_DIR"

docker compose stop n8n
trap 'docker compose start n8n' EXIT

cp -a docker-compose.yml "$DEST/"
[ -f .env ] && cp -a .env "$DEST/"
cp -a n8n_data "$DEST/"

# Die Sicherung enthält die .env mit Geheimnissen: nur für root lesbar.
chmod -R go-rwx "$DEST"

# Nur die letzten $KEEP Backups behalten
find "$BACKUP_DIR" -maxdepth 1 -type d -name 'n8n-*' | sort -r | tail -n +"$((KEEP + 1))" | xargs -r rm -rf

echo "Backup erstellt: $DEST"
