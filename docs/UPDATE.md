# Updates von n8n

## Grundregeln

1. Vor jedem Update legt `update.sh` automatisch ein Backup nach `$BACKUP_DIR/n8n-<Zeitstempel>` an.
2. Die Version steht nur in `.env` (`N8N_VERSION`). Nie `latest` verwenden.
3. n8n und Task-Runner bekommen immer denselben Tag.
4. Patch- und Minor-Updates sind unkritisch. Bei einem Sprung auf eine neue Hauptversion zuerst die Release Notes lesen und auf einer Kopie der Daten probieren.

## Update

```bash
# Version in /opt/n8n/.env anpassen, dann:
bash /opt/n8n/scripts/update.sh
bash /opt/n8n/scripts/check.sh
```

## Rollback

```bash
cd /opt/n8n
docker compose stop n8n
# Entweder alte Version in .env eintragen und starten:
docker compose up -d
# Oder das Backup zurückspielen:
cp -a /var/backups/n8n/n8n-<Zeitstempel>/n8n_data/. /opt/n8n/n8n_data/
docker compose up -d
```

## Vor einer neuen Hauptversion

1. In der n8n-Oberfläche den Migrationsbericht prüfen (Einstellungen, nur für Admins).
2. Auf Befunde zu Sub-Workflows, entfernten Nodes, Zugriff auf Umgebungsvariablen im Code-Node und Binärdaten-Modus achten.
3. Die `.env` auf Kompatibilität prüfen.
4. Auf einer Testkopie der Daten probieren, dann erst den Produktivbetrieb umstellen.
