#!/usr/bin/env bash
# Zustandsprüfung. Aufruf auf dem Server: bash /opt/ki/scripts/check.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
set -a
# shellcheck source=/dev/null
. ./.env
set +a
fehler=0
ok()   { echo "  OK      $1"; }
nein() { echo "  FEHLER  $1"; fehler=1; }

echo "Container"
for c in ollama open-webui; do
  if [ "$(docker inspect -f '{{.State.Running}}' "$c" 2>/dev/null)" = "true" ]; then ok "$c läuft"; else nein "$c läuft nicht"; fi
done

echo "Erreichbarkeit"
if ss -tln | grep ':11434 ' >/dev/null; then nein "Port 11434 ist auf dem Host offen"; else ok "Ollama-Port nicht veröffentlicht"; fi
if curl -fs -o /dev/null http://127.0.0.1:3010/health; then ok "Open WebUI antwortet lokal"; else nein "Open WebUI antwortet nicht"; fi
if docker exec n8n wget -qO- http://ollama:11434/api/version >/dev/null 2>&1; then
  ok "n8n erreicht http://ollama:11434"
else
  nein "n8n erreicht Ollama nicht"
fi
if curl -fs -o /dev/null "https://$DOMAIN" 2>/dev/null; then ok "https://$DOMAIN erreichbar"; else echo "  OFFEN   https://$DOMAIN noch nicht eingerichtet"; fi

echo "Modelle"
docker exec ollama ollama list

probe="$(mktemp)"
echo "Probelauf mit $MODEL (kann eine Minute dauern)"
# --verbose schreibt die Messwerte nach stderr, "eval rate" ist das Erzeugungstempo.
if docker exec ollama ollama run "$MODEL" --think=false --verbose \
     "Erkläre in zwei Sätzen, was ein Server ist." 2>"$probe"; then
  grep -E '^eval rate|^total duration' "$probe" | sed 's/^/  /'
else
  nein "Probelauf fehlgeschlagen: $(tail -1 "$probe")"
fi
rm -f "$probe"

echo "Speicher"
free -h | sed 's/^/  /'
exit $fehler
