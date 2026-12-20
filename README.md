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

## Einrichtung

1. Konfiguration erstellen:

   ```sh
   cp config/hetzner_dyndns.config.php.example config/hetzner_dyndns.config.php
   ```

2. In der Datei `zone_name`, `console_token` und `auth_password` setzen.
   `zone_name` ist die in der Hetzner Console verwaltete Zone, z. B.
   `example.com`; der Router sendet den vollständigen DynDNS-Namen, z. B.
   `zuhause.example.com`.

3. Die Datei vor anderen lokalen Benutzern schützen. Sie muss für UID 33
   (`www-data` im Container) lesbar sein. Zum Beispiel auf einem Linux-Host
   ohne User-Namespace-Remapping:

   ```sh
   sudo chown root:33 config/hetzner_dyndns.config.php
   sudo chmod 640 config/hetzner_dyndns.config.php
   ```

   Bei Rootless Docker oder User-Namespace-Remapping die Rechte entsprechend
   den abgebildeten Container-IDs vergeben. Keine echten Zugangsdaten ins
   Repository oder Image schreiben.

4. Starten:

   ```sh
   docker compose up -d --build
   docker compose logs -f
   ```

   Der Retry-Dienst arbeitet ausstehende Updates alle fünf Minuten erneut ab.
   Die SQLite-Datenbank liegt im Docker-Volume `dyndns-data`. Beim normalen
   `docker compose down` bleibt das Volume erhalten.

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
Hostname ist der vollständige DynDNS-Name; Benutzername und Passwort stammen
aus der Konfiguration. Update-Server ist der feste HTTPS-Hostname des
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

Das PHP-Basisimage bei Sicherheitsupdates neu bauen
(`docker compose build --pull` und `docker compose up -d`). Der Bridge-Code
bleibt dabei auf dem festgelegten Commit; für ein Upstream-Update müssen Commit
und Prüfsumme im Dockerfile bewusst aktualisiert werden. PHP-Sicherheitsupdates
und die Sicherheitshinweise im Upstream-Projekt beachten.
