# Hetzner DynDNS Bridge in Docker

Docker-Aufbau für die [Hetzner DynDNS Bridge](https://github.com/woehrl/hetzner-dyndns)
aus der Hetzner Community. Die Bridge nimmt DynDNS2-Updates entgegen und
aktualisiert bestehende DNS-Einträge über die Hetzner Console API. Der
Upstream-Quellstand ist im `Dockerfile` auf einen Commit und SHA-256 festgelegt.

## Voraussetzungen

- Docker und Docker Compose **auf dem Hetzner-Server**.
- Eine bestehende Domain oder delegierte Subdomain als DNS-Zone in der
  Hetzner Console, mit vorher angelegten A- und/oder AAAA-Einträgen für den
  DynDNS-Namen. Die Bridge erstellt keine Einträge.
- Ein Hetzner-Console-Projekt-API-Token mit Lese- und Schreibrechten sowie
  ein separates starkes Passwort für den Router.
- Ein fester Hostname für den Update-Dienst, der auf den Hetzner-Server zeigt,
  und ein HTTPS-Reverse-Proxy auf diesem Server.

**Achtung:** Die Bridge ersetzt alle Werte des jeweiligen A- bzw.
AAAA-RRsets. Verwende eigene Einträge, die nicht für andere Zwecke gebraucht
werden. Das API-Token kann je nach Projektberechtigung auch andere Ressourcen
verändern; möglichst ein separates Projekt mit minimalen Rechten verwenden.

## Einrichtung mit Portainer

1. Die GitHub Action `Build and publish image` baut beim Push eines
   Versions-Tags wie `v1.0.0` das gleichnamige Image
   `ghcr.io/tiramon/dyndns:v1.0.0`. Vor dem Deploy muss der Workflow
   erfolgreich abgeschlossen sein. Das GHCR-Paket muss öffentlich sein oder
   in Portainer eine Registry-Anmeldung eingerichtet werden.

   Falls der Tag-Push keinen Workflow startet, kann er unter **Actions →
   Build and publish image → Run workflow** manuell gestartet werden: Als
   Branch `main` und als `version` den bereits existierenden Git-Tag auswählen
   bzw. eintragen. Der Workflow baut den Code genau dieses Tags. Bestehende
   Image-Versionen nicht absichtlich erneut veröffentlichen.

2. In Portainer unter **Stacks → Add stack → Git repository** das Repository
   `https://github.com/tiramon/dyndns.git`, Branch `main` und Compose-Pfad
   `compose.yaml` auswählen. Der Stack verwendet ein fertiges Image und
   benötigt keine relativen Datei-Mounts.

3. Unter **Environment variables** in Portainer setzen:

   | Variable | Bedeutung |
   | --- | --- |
   | `HETZNER_ZONE` | DNS-Zone in der Hetzner Console, z. B. `example.com` |
   | `HETZNER_API_TOKEN` | Hetzner Console API-Token mit DNS-Schreibrechten |
   | `DDNS_AUTH_PASSWORD` | Starkes, separates Passwort für den Router |
   | `DDNS_AUTH_USER` | Optional; Standard: `update` |
   | `DDNS_TTL` | Optional; Standard: `300` Sekunden |

   Keine echten Zugangsdaten ins Repository schreiben. Portainer- und
   Docker-Administratoren können die Variablen einsehen; sie sind keine
   verschlüsselten Secrets.

4. Stack deployen. Der Retry-Dienst arbeitet ausstehende Updates alle fünf
   Minuten erneut ab. Die SQLite-Datenbank liegt im Docker-Volume
   `dyndns-data`; das Volume regelmäßig sichern.

5. Einen vorhandenen Reverse Proxy so konfigurieren, dass
   `https://ddns.example.com` an `http://127.0.0.1:18080` weiterleitet.
   Port 18080 ist absichtlich nur lokal erreichbar; **ohne HTTPS keinen Router
   verbinden**. Falls der Proxy selbst in einem Container läuft, muss sein
   Zugang zum Bridge-Container über ein gemeinsames Docker-Netzwerk oder eine
   passende Host-Konfiguration eingerichtet werden.

   Der Proxy muss die Basic-Auth- und Query-Parameter weiterreichen und darf
   keine Zugangsdaten oder Query-Strings protokollieren. Die Bridge vertraut
   bei fehlendem `myip` dem `X-Forwarded-For`-Header: Der Proxy muss vom Client
   gelieferte Forwarding-Header entfernen und selbst vertrauenswürdig setzen.
   Vor direktem Zugriff auf den internen HTTP-Port schützen. Möglichst die
   IP-Adresse explizit als `myip` übertragen.

6. Update-Endpunkt testen, zunächst ohne Zugangsdaten und ohne Änderung:

   ```sh
   curl -i https://ddns.example.com/nic/update
   ```

   Erwartet wird `401 Unauthorized`. Anschließend mit Router oder einem
   authentifizierten Client und tatsächlicher öffentlicher Adresse testen.
   Bei Erfolg antwortet die Bridge mit `good` oder `nochg`.

## Speedport Smart 3

Im Expertenmodus unter **Internet → Dynamic DNS** „Anderer Anbieter“ wählen.
Hostname ist der vollständige DynDNS-Name, z. B. `zuhause.example.com`;
Benutzername und Passwort entsprechen den Portainer-Variablen. Update-Server ist der feste HTTPS-Hostname des
Hetzner-Servers, Protokoll HTTPS, Port 443.

Je nach Firmware kann der Speedport den Pfad selbst vorgeben und IPv4 und IPv6
unterschiedlich übermitteln. Die Bridge unterstützt `/nic/update` sowie
kommagetrennte Adressen in `myip`; ob beides mit dem konkreten Router
funktioniert, muss im Live-Test überprüft werden. Die IPv6-Adresse des Routers
ist nicht automatisch die eines Geräts im Heimnetz.

## Betrieb und Updates

`docker compose logs bridge retry` zeigt Fehler und Wiederholungen. Der
Apache-Access-Log enthält keine Query-Strings; auch der vorgeschaltete Proxy
muss entsprechend konfiguriert werden. Das Volume regelmäßig sichern.

Für ein Update eine neue Version in **beiden** `image`-Zeilen der
`compose.yaml` eintragen, committen und anschließend einen gleichnamigen
Git-Tag auf diesem Commit erstellen und pushen, z. B.:

```sh
git tag -a v1.0.1 -m "Version 1.0.1"
git push origin main
git push origin v1.0.1
```

Nach erfolgreichem Workflow den Stack in Portainer aktualisieren. Neue
Versionen immer unter einem neuen Tag veröffentlichen, bestehende Tags nicht
überschreiben. Ein Tag ist technisch veränderbar; für einen kryptografisch
festen Image-Stand müsste stattdessen ein Digest verwendet werden.

Das PHP-Basisimage für Sicherheitsupdates mit einer neuen Version bauen.
Der Bridge-Code bleibt dabei auf dem festgelegten Commit; für ein
Upstream-Update müssen Commit und Prüfsumme im Dockerfile bewusst aktualisiert
werden. PHP-Sicherheitsupdates und die Sicherheitshinweise im Upstream-Projekt
beachten.
