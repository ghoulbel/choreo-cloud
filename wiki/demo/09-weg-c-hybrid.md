<!-- confluence-id: 1437007882 -->
# 09 Weg C – Hybrid

Weg C verbindet die Choreo-Cloud-Control-Plane (Integon, EU) mit einem **self-hosted Gateway** auf dem Demo-Rechner: die Cloud steuert, unser Gateway setzt durch. Weg A ist der fully-managed Pfad, Weg B der vollständig selbst betriebene Pfad – Weg C ist der Hybrid aus beidem.

**Was dieser Guide leistet:** Du kannst die komplette Konfiguration noch einmal aufsetzen und jede Stufe gegenprüfen. Alle Schritte sind am 06.12.2026 gegen die echte integon-Console und den `wso2apip-api-gateway-1.2.0`-Stack ausgeführt und verifiziert worden. Überall, wo der Originalverlauf nicht reproduzierbar ist (Einmal-Token), steht der Grund dabei.

**Kurzfassung des Nachweises:** Connect `to=connected` · Admin-Health `200` · Konsole: Self-hosted **1 Active** · CLI-erstellte API wird in der Konsole sichtbar (gateway-discovered, read-only) · Aufruf über das Gateway: **HTTP 200** mit echten Daten · `basic-ratelimit` **5/min → HTTP 429** · **Custom Policy** `transform-payload-case` v1.0.0 sichtbar im Tab *Policies* (55 Policies im Manifest).

## Voraussetzungen

| Baustein | Voraussetzung |
|---|---|
| Docker + Compose | `docker compose version` → v5.x (getestet mit v5.8.1) |
| unzip, curl | für Download und Health-Checks |
| Console-Zugang | integon-Organisation, EU-Tenant (25 Tage Trial-Restlaufzeit am 06.12.2026; endet **2026-12-31**) |
| Offene Ports am Host | `18443`, `18080`, `18081`, `19090`, `19094`, `19011`, `19901`, `19002`, `19003` müssen frei sein (Weg-B-Ports bleiben unberührt) |
| Weg B | unangetastet: eigener Compose-Stack, eigenes Netzwerk, keine gemeinsamen Volumes |

## Schritt 1 – Self-hosted Gateway in der Konsole anlegen

Console: `console.eu.cloud.choreolabs.com` → Organization `integon` → Project `Demo` → **Manage → API Gateways → Add API Gateway**.

| Feld | Wert |
|---|---|
| Hosting | **Self-hosted API gateway** |
| Gateway Type | **API Gateway** (Event Gateway ist *Coming soon*) |
| Name | `ROG Hybrid Demo` |
| Description | frei, z.B. *Hybrid self-hosted Gateway auf dem Demo-Rechner* |
| Environment | `development` |
| API Gateway Version | **API-Gateway v1.2** (Latest) |
| URL | `https://localhost:18443` |

Klick **Add API Gateway**. Die Seite springt auf die Detailansicht, Status: **Inactive**. Mit `development-rog-hybrid-demo` wirst du das Gateway später im Deploy-Dialog ansprechen – self-hosted ist nie der Default, es muss pro Deploy explizit gewählt werden.

> **Routen-Falle:** `/api-gateways` → 404 *not part of the API Platform MVP*. Die korrekte Seite ist `/gateways`.

## Schritt 2 – Gateway-Stack auf dem Host vorbereiten

```bash
cd ~/Documents/choreo-weg-b/hybrid-demo
curl -sLO https://github.com/wso2/api-platform/releases/download/gateway/v1.2.0/wso2apip-api-gateway-1.2.0.zip
unzip wso2apip-api-gateway-1.2.0.zip
cd wso2apip-api-gateway-1.2.0
./scripts/setup.sh
```

`setup.sh` erzeugt das Listener-TLS-Zertifikat, den AES-256-At-Rest-Key und `api-platform.env`. **Das Admin-Passwort wird genau einmal ausgegeben und nicht gespeichert** – es landet in `setup-output.log` (Klartext!). Nach der Demo: `shred`/`chmod 600`. Die `api-platform.env` enthält danach nur den bcrypt-Hash (`APIP_GW_CONTROLLER_AUTH_BASIC_ADMIN_PASSWORD_HASH`), nie den Klartext.

## Schritt 3 – Control-Plane-Verbindung konfigurieren

Auf der Gateway-Detailseite in der Konsole: Tab **Quick Start**.

1. Schritt 3 *Configure the Gateway* – Klickpiste beachten: Der im Code-Block sichtbare Befehl enthält einen **Platzhalter-Token** (typisch ~20 Zeichen, oursstrikt-Form erkennbar). Der echte Registration-Token steht nur hinter dem **Copy**-Button neben dem Block.
2. Copy-Button klicken (echte User-Aktion; synthetische Events erreichen die Zwischenablage nicht).
3. Den Befehl **ohne Token im Klartext** in `api-platform.env` übernehmen, z.B. via Pipe + Append. Erwartete Zeilen:

```bash
cat >> api-platform.env << 'ENVFILE'
APIP_GW_CONTROLLER_CONTROLPLANE_HOST=api.eu.cloud.choreolabs.com/api-management/connect
APIP_GW_CONTROLLER_CONTROLPLANE_TOKEN=<einmaliger Registration-Token>
ENVFILE
```

4. Ergänzend (Doku-Empfehlung statt Default):

```bash
printf 'APIP_GW_CONTROLLER_CONTROLPLANE_INSECURE_SKIP_VERIFY=false\n' >> api-platform.env
chmod 600 api-platform.env
```

**Fallen, die wir gelöst haben:**
- `sed 's/^\$ //'` greift nicht, weil der Console-Copy `$cat >> …` ohne Leerzeichen liefert → stilles Nichts-Tun. Korrekt: `sed 's/^\$//'`.
- Der sichtbare Code-Block-Token ist ein Platzhalter → Verbindungsfehler `401 bad handshake` („invalid or revoked token“) mit fatalem Exit des Controllers. Immer die strict-Shape prüfen (`^APIP_GW_CONTROLLER_CONTROLPLANE_TOKEN=[A-Za-z0-9._~+/=-]{20,}$`) und per Copy-Button ersetzen.
- Backup vor dem Rewrite: `cp api-platform.env api-platform.env.bak-configure-<ts>`

## Schritt 4 – Host-Ports ummappen (Weg B unangetastet)

`docker-compose.override.yaml` im Stack-Verzeichnis (alles über 19000, Container-Ports unverändert):

```yaml
services:
  gateway-controller:
    ports: !override
      - "19090:9090"   # REST API
      - "19094:9092"   # Admin API
      - "19011:9091"   # Metrics
  gateway-runtime:
    ports: !override
      - "18443:8443"   # HTTPS ingress
      - "18080:8080"   # HTTP ingress
      - "18081:8081"   # xDS-managed API listener
      - "19901:9901"   # Envoy admin
      - "19002:9002"   # Admin API
      - "19003:9003"   # Metrics
  jaeger:
    ports: !override
      - "26686:16686"
      - "24268:14268"
  otel-collector:
    ports: !override
      - "24317:4317"
      - "24318:4318"
  opensearch:
    ports: !override
      - "29200:9200"
      - "29600:9600"
  opensearch-dashboards:
    ports: !override
      - "25601:5601"
  prometheus:
    ports: !override
      - "29092:9090"
  grafana:
    ports: !override
      - "23000:3000"
```

Prüfen und starten:

```bash
docker compose config --quiet   # muss fehlerfrei sein
docker compose up -d            # startet nur controller + runtime (Profil-Dienste aus)
```

## Schritt 5 – Verbindung verifizieren

```bash
# Admin-Health (öffentlich, kein Auth nötig):
curl -s --max-time 5 -o /dev/null -w "%{http_code}\n" http://localhost:19094/api/admin/v1/health   # → 200

# Controller-Log:
cd ~/Documents/choreo-weg-b/hybrid-demo/wso2apip-api-gateway-1.2.0
docker compose logs gateway-controller | grep -E "disconnected|connected"
# → "Connection state changed" from=disconnected to=connecting
# → "Connection state changed" from=connecting to=connected
```

Konsole: **Manage → Gateways → Self-hosted API gateways** → `ROG Hybrid Demo` muss **Active** sein (Cloud-Tab weiterhin *1 Active – Default*).

## Schritt 6 – CLI-erstellte API wird in der Konsole sichtbar (gateway-discovered)

Annotation `gateway.api-platform.wso2.com/project-id` ist **Pflicht** – ohne sie lehnt die Control Plane ab (`a project is required as the gateway.api-platform.wso2.com/project-id metadata annotation`).

```yaml
# hybrid-probe.yaml
apiVersion: gateway.api-platform.wso2.com/v1
kind: RestApi
metadata:
  name: hybrid-discovery-probe-v0.1
  annotations:
    gateway.api-platform.wso2.com/project-id: demo        # Project-Handle
spec:
  displayName: Hybrid Discovery Probe
  version: v0.1
  context: /hybrid-probe/$version
  upstream:
    main:
      url: https://api.open-meteo.com/v1
  operations:
    - method: GET
      path: /forecast
```

```bash
curl -s -X POST http://localhost:19090/api/management/v1/rest-apis \
  -u "admin:$PW" -H 'Content-Type: application/yaml' \
  --data-binary @hybrid-probe.yaml
# → HTTP 201, {"status":{"state":"deployed", …}}
```

`$PW` = Admin-Passwort aus `setup-output.log` (oder das selbst gewählte). Danach:

```bash
docker compose logs gateway-controller | grep -E "import-gateway-artifacts|control plane"
# → Pushing artifacts to control plane url=…/import-gateway-artifacts count=1
# → Pushed artifacts to control plane total=1 success=1 failed=0
```

Konsole: Project `Demo` → API-Liste → **Hybrid Discovery Probe** – gateway-discovered, **read-only** (*This API was created from a gateway … deploy, promote and stop actions are managed by the gateway*). Die Control Plane materialisiert die Operationen nicht (UI: *This API's definition does not expose any operations yet*).

## Schritt 7 – Aufruf und Policies (Runtime-Beweis)

```bash
curl -sk -D - -o /dev/null \
  "https://localhost:18443/hybrid-probe/v0.1/forecast?latitude=47.42&longitude=9.37&current_weather=true"
# → HTTP/2 200
#   x-ratelimit-limit: 5 · x-ratelimit-remaining: 4 · x-ratelimit-window: 60
#   x-hybrid-probe: gateway-discovered   (set-headers greift)
#   body: echte open-meteo-Daten (St. Gallen, Elevation 679 m)
```

Burst-Test (6. Aufruf im 60s-Fenster scheitert):

```bash
for i in $(seq 1 7); do
  curl -sk -m 10 -o /dev/null -w "call $i: %{http_code}\n" \
    "https://localhost:18443/hybrid-probe/v0.1/forecast?latitude=47.42&longitude=9.37&current_weather=true"
done
# → 4×200 (Restbudget 4 nach Schritt 7-Aufruf), danach 3×429
```

Die 429-Entscheidung fällt **im Gateway** (basic-ratelimit) – ein Weg-B-typischer, gateway-lokaler Effekt, **kein** Partner-Plan/Entitlement der Cloud.

### Policies: gateway-seitig — oder Drag & Drop (UI-erstellte APIs)

Die Policy-Bindung hängt vom Erstellungsweg der API ab:

- **Gateway-discovered APIs** (per CLI/PUT angelegt, wie die Probe): Konsole ist **read-only** — kein Policy-Feld im Create-Flow, keine Palette am API-Detail; Policy-Bindung nur gateway-seitig (PUT `/api/management/v1/rest-apis/{id}` bzw. `ap gateway apply`, siehe folgendes Beispiel).
- **UI-erstellte APIs** (z. B. *Swiss Transport API*, *St. Gallen Weather*): **Develop → Policies** zeigt *Global policies* (applied to every resource) und *Resource policies*; *Available policies — Drag onto Global policies or a resource* listet den Policy Hub **inklusive Custom-Policies**. Verifiziert 2026-12-06: **Transform Payload Case** v1.0.0 *Custom* steht dort als erster Eintrag; *Global* zeigt JWT Auth + Subscription Validation; Drag & Drop ist erreichbar, ohne sie auf die API zu ziehen (nur gesichtet, nicht angewendet).
- **Verfügbarkeit ≠ Wirksamkeit**: `transform-payload-case` ist im Org-Manifest und in der Palette sichtbar; durchsetzbar ist sie nur in Gateway-Images, die die Policy enthalten (unser ROG-Hybrid-Build, nicht das Cloud-Default-Gateway). Der konsistente Pfad wäre UI-API anlegen → auf das **Self-hosted**-Gateway deployen → Drag&Drop-Bindung → Aufruf über den Hybrid. **Nicht ausgeführt.**

Anmerkung zur früheren Fassung dieses Absatzes: Die pauschale Aussage „die Konsole hat keinen Policy-Pfad“ war zu weit gefasst — sie gilt nur für gateway-discovered APIs; das API-Detail UI-erstellter APIs hat sehr wohl einen Policies-Editor.

```bash
curl -s -X PUT http://localhost:19090/api/management/v1/rest-apis/hybrid-discovery-probe-v0.1 \
  -u "admin:$PW" -H 'Content-Type: application/yaml' --data-binary @probe-with-policies.yaml
```

Beispiel `probe-with-policies.yaml` (Ausschnitt):

```yaml
metadata:
  name: hybrid-discovery-probe-v0.1
  annotations:
    gateway.api-platform.wso2.com/project-id: demo
spec:
  displayName: Hybrid Discovery Probe
  version: v0.1
  context: /hybrid-probe/$version
  upstream:
    main:
      url: https://api.open-meteo.com/v1
  policies:
    - name: basic-ratelimit
      version: v1
      params:
        limits:
          - timeUnit: minute
            unitTime: 1
            limit: 5
    - name: set-headers
      version: v1
      params:
        response:
          headers:
            - name: x-hybrid-probe
              value: gateway-discovered
  operations:
    - method: GET
      path: /forecast
```

Antwort `200` bestätigt die Übernahme; der Controller re-pushed die Definition (`import-gateway-artifacts … success=1`).

## Schritt 8 – Eigene Custom Policy bauen und in der Konsole sehen

Referenz: `api-gateway_self-hosted-gateways_custom-policies_` (Doku *Adding Custom Policies*, API-Gateway v1.2) – filePath-Policies werden als **Custom** markiert.

1. Sample laden:

```bash
cd ~/Documents/choreo-weg-b/hybrid-demo/wso2apip-api-gateway-1.2.0
mkdir -p policies/transform-payload-case
# Sample-Dateien (go.mod, go.sum, policy-definition.yaml, transformpayloadcase.go)
# nach policies/transform-payload-case/ legen; Name/Version darin:
#   name: transform-payload-case · version: v1.0.0
```

2. `build.yaml` ergänzen:

```yaml
policies:
  - filePath: ./policies/transform-payload-case
```

3. Bauen:

```bash
ap gateway image build --name hybrid-demo-gateway
# → Built gateway images with 55 policies
```

4. `docker-compose.override.yaml` um Image-Pins ergänzen (Ports-Override bleibt):

```yaml
services:
  gateway-controller:
    image: ghcr.io/wso2/api-platform/hybrid-demo-gateway-gateway-controller:1.2.0
    ports: !override [ … unverändert … ]
  gateway-runtime:
    image: ghcr.io/wso2/api-platform/hybrid-demo-gateway-gateway-runtime:1.2.0
    ports: !override [ … unverändert … ]
```

5. Neu starten und prüfen:

```bash
docker compose config --quiet
docker compose up -d --force-recreate gateway-controller gateway-runtime
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:19094/api/admin/v1/health   # → 200
docker compose logs gateway-controller | grep -E "build-manifest|manifest to control plane"
# → Parsed build-manifest.yaml … localCount=13 totalCount=55
# → Successfully pushed gateway manifest to control plane … policy_count=55
```

6. Konsole: Gateway-Detail → Tab **Policies** → Suche `transform-payload-case` → Eintrag **v1.0.0 · Custom · Sync**. Der Sync-Button macht die Policy org-weit verfügbar – **das ist eine Org-Mutation, kein Anzeige-Element**; bewusst klicken, danach einmal prüfen (Entwickler-Ansicht), was wirklich persistent wurde.

**Builder-Falle (mit Workaround):** `gateway-builder:1.2.0` enthält **Go 1.26.5**; 12 offizielle Policy-Module verlangen `go 1.26.10` → 30-s-Timeout im Builder (`exit status 10`). Das `ap --fetch-timeout`-Flag wird fälschlich an den Builder durchgereicht (`exit status 2`). Netzwerk ist nicht die Ursache (curl → proxy.golang.org: 200 in 0.3 s). Workaround: die betroffenen Module als lokale filePath-Policies mit gepatchter `go`-Zeile (`go 1.26.5`) vendorieren. Folge: sie erscheinen als **Custom** statt *Policy Hub* – funktional identisch, aber ehrlicherweise so benennen.

## Architektur: Control Plane vs. Data Plane – und was ein Commit triggert

**Getrennt, aber live gekoppelt:**

- **Control Plane (CP)** = Choreo Cloud (`api.eu.cloud.choreolabs.com`): Registry, Projekte, Deploy-Orchestrierung, Policy-Manifest, Portal-Ingestion. Sie bedient **keinen** Traffic.
- **Data Plane (DP)** = das self-hosted Gateway auf dem Demo-Host (Envoy-Runtime, `https://localhost:18443`): bedient Client ↔ Gateway ↔ Upstream direkt, ohne CP auf dem Datenpfad.
- **Verbindung = vom DP ausgehend**: Der Gateway-Controller baut eine **ausgehende WebSocket-Verbindung** zur CP (`wss://…/gateways/connect`). Keine eingehenden Ports am Host nötig. Verifiziert: `from=disconnected to=connecting` → `to=connected`.
- **Konsequenz**: CP nicht erreichbar ⇒ DP bedient mit dem letzten Konfigurationsstand weiter; neue Deploys, Sync und Re-Registrierung brauchen die CP. (Das Design-Verhalten „DP läuft bei CP-Ausfall weiter“ ist hier **nicht explizit gemessen**; beobachtet wurde das Startup-Verhalten: ohne Handshake fataler Controller-Exit.)

**Was triggert ein `git commit`?** – Für diese RestApis: **nichts.**

- Es ist kein Git-Repo mit Choreo verbunden, es existiert kein Deployment Track, kein Webhook – unsere APIs sind **gateway-discovered** (Push per CLI/Management-REST). Ein Commit ist ein No-op für diese APIs.
- Choreo triggert aus Git nur **Komponenten** (Service/Web/Task) mit angebundenem Repo: Seite *Build* → **Auto Build on Commit**; *Deployment Tracks* branch-gebunden, **PR-Merge triggert Dev-Deploy** (Doku: `choreo-concepts/ci-cd`, `choreo-concepts/deployment-tracks`).
- **BYOI / External CI**: Ein Deploy lässt sich per HTTPS-POST an einen component-gebundenen Webhook auslösen (DevOps → External CI → *Manage Tokens*; laut Doku BYOI nur auf **Private Data Planes**). Betrifft Container-Images – **niemals** RestApi-CRs; es gibt keinen Webhook, der ein `rest-apis`-YAML aus git rollen würde.

**GitOps – was fehlt, was geht:**

- **Heute**: manuelles `ap gateway apply` bzw. Management-REST (`POST http://localhost:19090/api/management/v1/rest-apis`, Schritt 6).
- **GitOps-fähig**: Die RestApi-CRs sind YAML und commitbar. Pipeline-Skizze: GitHub Action → on push → `ap gateway apply -f apis/` gegen den Hybrid-Gateway (Admin-Basic-Auth als CI-Secret) → das Gateway re-pushed an die CP (`import-gateway-artifacts`, `success=1` heute bewiesen) → die Konsole zeigt den neuen Stand read-only an.
- **Nicht eingebaut**: „git push → CP deployed RestApi-CRs auf deinen self-hosted Gateway“ existiert so nicht; Gateway-Artefakte haben keinen Choreo-Trigger. Die Choreo-Deploy-Automatik (Auto Build on Commit / Deployment Tracks / Webhooks) deckt nur Choreo-Komponenten ab.
- Status: **GitOps-fähig, aber nicht verdrahtet und nicht getestet** – Pipeline und CI-Secret wären die fehlenden Bausteine.

## Teardown / Reset

```bash
cd ~/Documents/choreo-weg-b/hybrid-demo/wso2apip-api-gateway-1.2.0
docker compose down              # stoppen
# Registrierung in der Konsole: Gateway → Edit/Delete (die Konsole hat KEIN Regenerate/Rotate)
# Danach in der Konsole: Add API Gateway → neuer Registration-Token
shred -u setup-output.log        # falls Admin-Passwort darin steht
```

## Offene Punkte

- **Sync** der Custom Policy – explizites `go` nötig (Org-weite Freigabe); danach Develop → Policies prüfen
- **Probe-API** `hybrid-discovery-probe-v0.1` löschen (Gateway + die gateway-discovered Zeile in der Konsole) – `DELETE /api/management/v1/rest-apis/hybrid-discovery-probe-v0.1`
- **Weg-B-Admin-Passwort** rotiert (war in einem Arbeitstranskript exponiert; `demo`/`demo-k8s`, Weg-B zeigt unter `~/.wso2ap/config.yaml`)
- **Weg-A-UC2-403** – Plattform-Defekt, nur via WSO2/Choreo-Support lösbar; UC2 dort bleibt blockiert
- Konsolen-Passwort-Recovery: `setup-output.log` (Klartext) nicht liegen lassen
- **Trial endet 2026-12-31**
