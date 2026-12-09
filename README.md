# n8n selbst betreiben

n8n auf einem eigenen Linux-Server mit Docker Compose, nginx und HTTPS, dazu eine lokale KI mit Ollama und Open WebUI. Als Vorlage zum Nachbauen, mit Skripten für Backup, Update und Zustandsprüfung.

## Was es macht

- **n8n** läuft in Docker Compose mit festem Versions-Tag, getrenntem Task-Runner für Code-Nodes und korrekter Zeitzone.
- **nginx** nimmt Anfragen auf 80 und 443 an, leitet auf HTTPS um und gibt sie an n8n weiter. Der Port von n8n ist nach außen geschlossen (nur `127.0.0.1`).
- **Skripte** sichern die Daten (mit Rotation), aktualisieren n8n mit Backup und Health-Check und prüfen den Zustand: Container, Port, HTTPS, nginx, Zertifikat, Datenbank, letztes Backup, Speicherplatz.
- **Lokale KI** (Ollama und Open WebUI) läuft auf demselben Server. n8n erreicht sie intern über `http://ollama:11434`.

## Wie es funktioniert

```mermaid
flowchart LR
  I[Internet] -->|443| NG[nginx mit HTTPS]
  NG -->|127.0.0.1:5678| N[n8n]
  NG -->|127.0.0.1:3010| W[Open WebUI]
  N --> R[Task-Runner für Code-Nodes]
  N -->|intern, Port nicht veröffentlicht| O[Ollama]
  W --> O
```

Von außen ist nur nginx erreichbar. n8n, Open WebUI und Ollama binden entweder an `127.0.0.1` oder veröffentlichen gar keinen Port. Die Prüfskripte schlagen an, falls das nicht mehr stimmt.

## Technik

| Teil | Ordner | Inhalt |
|---|---|---|
| n8n | `n8n/` | `docker-compose.yml`, `.env.example`, Skripte `backup.sh`, `update.sh`, `check.sh` |
| Reverse Proxy | `nginx/` | Vorlagen für n8n und Open WebUI |
| Lokale KI | `ki/` | `docker-compose.yml`, `.env.example`, `install.sh` (Swap, Container, Modelle, Probelauf), `check.sh` |
| Dokumentation | `docs/` | Update und Rollback, allgemeine Härtungs-Checkliste |

Alle Domains, Pfade und Werte sind Platzhalter (`n8n.example.com`, `/opt/n8n`). Die echte `.env` wird nie committet, nur `.env.example`.

## Lokale KI und Datenschutz

Bei Ollama und Open WebUI verlassen weder Fragen noch hochgeladene Dokumente den eigenen Server. Das Modell läuft lokal, Open WebUI ist so eingestellt, dass keine externen Anbieter angesprochen werden (`ENABLE_OPENAI_API=false`). Für personenbezogene Daten ist das ein Argument im Sinne der DSGVO: keine Weitergabe an einen Dienstleister, volle Kontrolle über Speicherort und Löschung.

Der Preis ist die Leistung. Auf einem Server ohne Grafikkarte reichen kleine Modelle für Zusammenfassen, Umformulieren, Sortieren und einfache Fragen. Schwierige Aufgaben und lange Texte bleiben den großen Modellen vorbehalten. Dafür sind Speicher- und CPU-Grenzen gesetzt: Läuft das Modell über, stirbt nur der KI-Container.

## Sicherheit

- Port 5678 nur auf `127.0.0.1`, Ollama ohne veröffentlichten Port.
- Feste Image-Tags, Geheimnisse nur in `.env` mit Rechten 600.
- Backups enthalten die `.env` und sind nur für root lesbar.
- Die Härtung des Servers (SSH, Firewall, Updates, nginx) steht als allgemeine Checkliste in `docs/haertung.md`. Sie beschreibt das Vorgehen, nicht eine konkrete Maschine.

## Tests

Die CI (GitHub Actions) prüft bei jedem Push:

```bash
shellcheck n8n/scripts/*.sh ki/scripts/*.sh
docker compose -f n8n/docker-compose.yml --env-file n8n/.env.example config --quiet
docker compose -f ki/docker-compose.yml --env-file ki/.env.example config --quiet
```

Das sind fünf Skripte und zwei Compose-Dateien. Die Skripte selbst brauchen einen echten Server und laufen nicht in der CI.

## Starten

1. Server mit Docker, nginx und certbot vorbereiten (`docs/haertung.md`).
2. n8n: Ordner nach `/opt/n8n` kopieren, `cp .env.example .env`, Werte setzen (`openssl rand -hex 32` für den Runner-Token), `chmod 600 .env`, `docker compose up -d`.
3. nginx: `nginx/n8n.conf.example` anpassen, nach `/etc/nginx/sites-available/n8n` legen, `nginx -t`, dann `certbot --nginx -d n8n.example.com`.
4. Prüfen: `bash /opt/n8n/scripts/check.sh`. Von außen darf Port 5678 nicht antworten.
5. Lokale KI (optional): Ordner `ki/` nach `/opt/ki` kopieren, `bash /opt/ki/scripts/install.sh`, nginx-Vorlage `nginx/chat.conf.example` einrichten, danach sofort das Admin-Konto in Open WebUI anlegen und neue Registrierungen abschalten. In n8n eine Ollama-Zugangsdaten-Verbindung mit `http://ollama:11434` anlegen.

Backup per Cron, zum Beispiel täglich um 3 Uhr: `0 3 * * * bash /opt/n8n/scripts/backup.sh`. Updates: Version in `.env` ändern und `bash /opt/n8n/scripts/update.sh` ausführen (`docs/UPDATE.md`).

## Status

Der n8n-Teil ist die Grundlage meines eigenen n8n-Servers, den ich seit August 2025 betreibe. Die lokale KI ist als Vorlage ausgearbeitet und konfigurationsgeprüft, aber noch nicht im Betrieb.
