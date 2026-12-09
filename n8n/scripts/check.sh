#!/usr/bin/env bash
# Zustandsprüfung der n8n-Installation. Aufruf auf dem Server als root:
#   bash /opt/n8n/scripts/check.sh
# Erwartet GNU-Werkzeuge (Ubuntu/Debian): ss, date -d, df --output.
set -u

N8N_DIR="${N8N_DIR:-/opt/n8n}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/n8n}"
CONTAINER="${CONTAINER:-n8n}"

# Adresse aus der .env lesen, damit im Skript keine Domain steht
HOST_URL="${N8N_HOST_URL:-$(grep -E '^N8N_HOST_URL=' "$N8N_DIR/.env" 2>/dev/null | cut -d= -f2)}"
HOST_NAME="${HOST_URL#https://}"
HOST_NAME="${HOST_NAME%%/*}"

ok()   { echo "[OK]   $*"; }
warn() { echo "[WARN] $*"; }
fail() { echo "[FAIL] $*"; }

# 1. Container läuft
state=$(docker inspect -f '{{.State.Status}}' "$CONTAINER" 2>/dev/null)
if [ "$state" = "running" ]; then ok "Container $CONTAINER läuft"; else fail "Container $CONTAINER Status: ${state:-nicht gefunden}"; fi

# 2. Version
version=$(docker exec "$CONTAINER" n8n --version 2>/dev/null | tail -1)
echo "[INFO] n8n-Version im Container: ${version:-unbekannt}"

# 3. Port 5678 nur auf localhost
if ss -tln | grep -E '0\.0\.0\.0:5678|\[::\]:5678' >/dev/null; then
  fail "Port 5678 ist öffentlich erreichbar (sollte 127.0.0.1 sein)"
else
  ok "Port 5678 nicht öffentlich gebunden"
fi

# 4. HTTPS-Antwort über nginx
if [ -n "$HOST_NAME" ]; then
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$HOST_URL/healthz")
  if [ "$code" = "200" ]; then ok "$HOST_URL/healthz antwortet mit 200"; else warn "$HOST_URL/healthz antwortet mit $code"; fi
else
  warn "N8N_HOST_URL nicht gefunden, HTTPS-Prüfung übersprungen"
fi

# 5. nginx-Konfiguration
if nginx -t >/dev/null 2>&1; then ok "nginx-Konfiguration gültig"; else fail "nginx -t schlägt fehl"; fi

# 6. Zertifikat-Ablauf
if [ -n "$HOST_NAME" ]; then
  end=$(echo | openssl s_client -servername "$HOST_NAME" -connect "$HOST_NAME:443" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
  if [ -n "$end" ]; then
    days=$(( ( $(date -d "$end" +%s) - $(date +%s) ) / 86400 ))
    if [ "$days" -lt 14 ]; then warn "Zertifikat läuft in $days Tagen ab"; else ok "Zertifikat gültig, noch $days Tage"; fi
  fi
fi

# 7. Datenbank-Integrität (nur lesend)
db="$N8N_DIR/n8n_data/database.sqlite"
if [ -f "$db" ] && command -v python3 >/dev/null; then
  res=$(python3 -I -c "import sqlite3,sys; c=sqlite3.connect('file:' + sys.argv[1] + '?mode=ro', uri=True); print(c.execute('PRAGMA quick_check').fetchone()[0])" "$db" 2>&1)
  if [ "$res" = "ok" ]; then ok "SQLite quick_check: ok"; else fail "SQLite quick_check: $res"; fi
fi

# 8. Letztes Backup
last=$(find "$BACKUP_DIR" -maxdepth 1 -type d -name 'n8n-*' 2>/dev/null | sort | tail -1)
if [ -n "$last" ]; then ok "Letztes Backup: $last"; else warn "Kein Backup in $BACKUP_DIR gefunden"; fi

# 9. Speicherplatz
use=$(df --output=pcent / | tail -1 | tr -dc '0-9')
if [ "$use" -ge 85 ]; then warn "Festplatte zu $use% belegt"; else ok "Festplatte $use% belegt"; fi

# 10. Fehlerhafte Log-Einträge der letzten Stunde
errs=$(docker logs --since 1h "$CONTAINER" 2>&1 | grep -ci 'error' || true)
echo "[INFO] Log-Zeilen mit 'error' in der letzten Stunde: $errs"
