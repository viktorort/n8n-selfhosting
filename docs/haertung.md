# Härtung des Servers: allgemeine Vorlage

Eine Checkliste für einen frischen Ubuntu-Server, auf dem n8n und optional die lokale KI laufen. Sie beschreibt das Prinzip, nicht eine konkrete Maschine. Werte wie Domain, Benutzername und Ports sind Platzhalter.

## 1. Zugang

- Anmeldung per SSH nur mit Schlüssel. In `/etc/ssh/sshd_config.d/` setzen: `PasswordAuthentication no`, `PermitRootLogin prohibit-password` (oder besser einen eigenen Benutzer mit sudo).
- `fail2ban` für SSH installieren.
- `unattended-upgrades` für Sicherheitsupdates aktivieren.

## 2. Firewall

```bash
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw enable
```

Achtung: Docker trägt veröffentlichte Ports an `ufw` vorbei in die Firewall ein. Darum gilt die wichtigste Regel dieses Repos: Container veröffentlichen ihre Ports nur an `127.0.0.1` (`"127.0.0.1:5678:5678"`), nie ohne Adresse. Prüfung: `ss -tln` darf für 5678, 3010 und 11434 keine Adresse `0.0.0.0` zeigen. `n8n/scripts/check.sh` und `ki/scripts/check.sh` prüfen das.

## 3. Reverse Proxy

- Nur nginx lauscht auf 80 und 443. Port 80 leitet auf 443 um.
- Zertifikat über Let's Encrypt (`certbot --nginx`), automatische Erneuerung mit `certbot renew --dry-run` prüfen.
- `server_tokens off`, HSTS und `X-Content-Type-Options` (siehe `nginx/n8n.conf.example`).
- Vor jedem Neuladen `nginx -t`. Ein Fehler in einer Site legt sonst alle Sites auf dem Server lahm.

## 4. Container

- Feste Image-Tags statt `latest`, Updates bewusst über `update.sh`.
- Geheimnisse nur in `.env` (Rechte 600), nie in der Compose-Datei, nie in Git.
- Der Task-Runner-Broker (Port 5679) und die Ollama-API (Port 11434) werden nicht veröffentlicht. Die Ollama-API hat keine Anmeldung und darf nie ins Internet.
- Speicher- und CPU-Grenzen für das KI-Modell, damit ein überlaufendes Modell nicht n8n mitreißt.

## 5. Daten

- Regelmäßiges Backup (`n8n/scripts/backup.sh`, per Cron), Rotation über `KEEP`.
- Backups enthalten die `.env`, also nur für root lesbar ablegen und regelmäßig auch außerhalb des Servers sichern.
- Rücksicherung einmal wirklich probieren.

## 6. Nach dem Einrichten

- Bei Open WebUI das erste Konto sofort anlegen (wird Admin) und danach neue Registrierungen abschalten.
- Webhook-Pfade mit Zugriffsschutz versehen (Header-Token), wenn sie von außen erreichbar sind.
- Von einem fremden Rechner aus prüfen, dass nur 22, 80 und 443 antworten.
