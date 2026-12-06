<!-- confluence-id: 1436123174 -->
# 08 Weg B – Schritt für Schritt

Die Unterseite 02 erklärt *was* Weg A und Weg B sind. Diese Seite zeigt *wie* Weg B tatsächlich geht – so wie wir es für beide Use Cases gegen ein selbst betriebenes Gateway gemacht haben. Wenn du die Schritte nachvollziehst, kannst du APIs ohne Nachlesen aufsetzen und betreiben.

**Wo ist der Unterschied zu 07?** Weg A lebt in der Cloud-Konsole. Weg B lebt auf einem eigenen Standalone-Gateway (Open Source, Apache-2.0) und wird vollständig von der CLI aus bedient – Deploy, Policies und Rollback sind Code, nicht Klicks. Der Nachweis in der Demo läuft auf diesem Weg über deine eigene Monitoring-Pipeline, nicht über eine Cloud-Ansicht.

## Wo du dich bewegst

| Bereich | Wo | Wofür |
|---|---|---|
| **Gateway** (Standalone, `github.com/wso2/api-platform`) | Lokal auf diesem Demo-Rechner | Laufzeit: Policies, Rate Limits, Logs, Tracing |
| **`ap` CLI** (v0.9.3) | CLI-Binary, auf PATH (z. B. `~/.local/bin/ap`) – Download siehe unten | Control Plane für das Gateway: `ap gateway …` |
| **OpenSearch Dashboards** | `:5601` | Eigene Gateway-Logs |
| **Jaeger** | `:16686` | Eigene Traces (OpenTelemetry) |
| **API Portal and MCP Hub** (v1.0.0) | `https://localhost:9543` (UI), `:9243` (Plattform-API) | Der API-Katalog: Listing, Subscribe |

- **Gateway-Distribution:** `gateway/v1.2.0` (`wso2apip-api-gateway-1.2.0`)
- **Controller-Port:** `:9090`
- **Router-Ports:** `:8380` / `:8381`
- Gateway-Laufzeitzustand (RestApis via `ap` angewendet, Portal-Stand, Zertifikate, `.sub-token`, `transport-private.pem`) liegt auf dem Demo-Rechner unter `~/Documents/choreo-weg-b/uc2/` – **nicht** im Repo. Die credential-freien Artefakte sind im Repo unter `weg-b/uc2/` committed (`uc2-api.yaml`, `uc2-api-xml.yaml`, `uc2-setup.sh`, `uc2-jwt.py`, `subscription-plan.yaml`).

## Download und Installation

Beide kommen aus den GitHub-Releases von `wso2/api-platform` — nichts davon liegt im Demo-Repo.

**Gateway (Linux x86_64):**

```sh
curl -sLO https://github.com/wso2/api-platform/releases/download/gateway/v1.2.0/wso2apip-api-gateway-1.2.0.zip
unzip wso2apip-api-gateway-1.2.0.zip
cd wso2apip-api-gateway-1.2.0/scripts
./setup.sh            # AES-256-Key, Listener-Zertifikat, Admin-Credentials
docker compose up -d
```

**`ap` CLI (Linux x86_64):**

```sh
curl -sLO https://github.com/wso2/api-platform/releases/download/ap/v0.9.3/ap-linux-amd64-v0.9.3.zip
unzip ap-linux-amd64-v0.9.3.zip
chmod +x ap-linux-amd64-v0.9.3/ap
cp ap-linux-amd64-v0.9.3/ap ~/.local/bin/ap    # oder ein anderer Verzeichnis auf PATH
ap version
```

- Andere Plattformen: gleicher Namensaufbau `ap-<os>-<arch>-v0.9.3.zip` (linux-arm64, darwin-amd64/arm64, windows-amd64/arm64) — siehe `https://github.com/wso2/api-platform/releases`
- Danach `ap gateway add` → `ap gateway health` wie in UC1 §1.

## Allgemeines Muster

1. Gateway entpacken, `./scripts/setup.sh` ausführen, `docker compose up -d`
2. **`ap gateway add`** → **`ap gateway health`**
3. API als `RestApi`-YAML beschreiben (URI-Template, Upstream, Policies)
4. **`ap gateway apply --file api.yaml`** – API und Policies in einem Schritt
5. End-to-end testen und die Reihenfolge verstehen: UC1 401 → 200 → 429 · UC2 401 → 403 → 200
6. Observability nur bei Bedarf: `--profile logging` (OpenSearch), `--profile tracing` (Jaeger)

## Use Case 1 – Open-Meteo (einfach)

### 1. Gateway aufsetzen

```sh
unzip wso2apip-api-gateway-1.2.0.zip
cd wso2apip-api-gateway-1.2.0/scripts
./setup.sh            # AES-256-Key, Listener-Zertifikat, Admin-Credentials
docker compose up -d
```

Danach die CLI anbinden:

```sh
ap gateway add --display-name demo --server http://localhost:9090 --auth basic
ap gateway use --display-name demo
ap gateway health     # → healthy
```

### 2. API anlegen und anwenden

Voraussetzung: Gateway läuft (`docker compose up -d`) und die CLI ist verbunden:

```sh
ap gateway use --display-name demo
ap gateway health     # → healthy
```

Alle Befehle ab Repo-Root (`~/Documents/choreo-cloud`); Pfade in anderen
Verzeichnissen entsprechend anpassen.

> **Hinweis:** `ap` versteht kein OpenAPI/Swagger – es gibt keinen OpenAPI-Import und keine automatische Synchronisation. Der Weg-B-Gateway konsumiert nur `kind: RestApi`-YAML (angewendet via `ap gateway apply --file`). Die OpenAPI-Spec bleibt der Konsumenten-Vertrag bzw. die Doku und wird vom Gateway nicht geladen. Sie bleibt z. B. unter `demo/uc1-weather/openapi.yaml` im Repo; bei Änderungen muss die `operations:`-Liste in der RestApi manuell nachgezogen werden (keine Spec-Validierung).

`RestApi` unter `/open-meteo/$version`, Upstream `https://api.open-meteo.com/v1`:

```sh
ap gateway apply --file weg-b/uc1/api.yaml
```

Erwartetes Ergebnis: `open-meteo-api-v1.0` im Zustand `deployed`
(prüfen mit `ap gateway rest-api list`).

Policies (in derselben YAML, `policies:`-Block):

- `api-key-auth` – Header `API-Key`
- `basic-ratelimit` – **3 Requests / 1 Minute**

API-Key einmalig erstellen (der Key wird **nur einmal** angezeigt):

```sh
ap gateway rest-api api-key create --file weg-b/uc1/api-key.yaml
```

Der Key-Name kommt aus `metadata.name` der ApiKey-Datei (hier `demo-openmeteo-key`). `ap gateway rest-api api-key list --id open-meteo-api-v1.0` zeigt nur Metadaten (Name, Status, Ablaufdatum), nie den Plaintext:

```sh
ap gateway rest-api api-key list --id open-meteo-api-v1.0
```

Key direkt danach merken, z. B. `UC1_API_KEY=<plaintext>`.

**`create` vs. `regenerate`:**
- `create` wird **einmal pro Key-Name** verwendet und zeigt den Plaintext genau einmal an.
- Für einen frischen Wert **desselben** Keys: `ap gateway rest-api api-key regenerate --id open-meteo-api-v1.0 --key-name demo-openmeteo-key` – der bisherige Wert wird damit ungültig (ältere Kopien liefern 401); der neue Plaintext wird **einmal** angezeigt.
- Mehrere parallel gültige Keys: zweite ApiKey-CR mit anderem `metadata.name` anlegen und erneut `create --file` ausführen.
- Nach `create` / `regenerate` ca. 10 Sekunden warten (xDS-Push an den Runtime), bevor getestet wird.

### 3. Was du danach siehst

Tests gegen den Docker-Ingress `https://localhost:8443` (self-signed, daher `-k`):

```sh
# Ohne Key → 401
curl -sk -o /dev/null -w '%{http_code}\n' \
  "https://localhost:8443/open-meteo/v1.0/forecast?latitude=47.42&longitude=9.37&current_weather=true"

# Mit Key, viermal hintereinander → 200 200 200 429
for i in 1 2 3 4; do
  curl -sk -H "API-Key: $UC1_API_KEY" -o /dev/null -w '%{http_code}\n' \
    "https://localhost:8443/open-meteo/v1.0/forecast?latitude=47.42&longitude=9.37&current_weather=true"
done
```

Oder mit dem Repo-Skript:

```sh
UC1_API_KEY=<plaintext> weg-b/uc1/test.sh
```

| Test | Ergebnis |
|---|---|
| Aufruf ohne Key | **401** |
| Aufruf mit Key | **200** |
| Vier schnelle Aufrufe | **200 200 200 429** |

Hinweise: Der 429 zeigt das 3/min-Limit des Weg B (lokal, Demo-Scope) — kein
Cloud-Verhalten. Nach 60 s ist das Fenster wieder frei. Das Limit gilt pro API (`apiname`), nicht pro API-Key.

### 4. Monitoring (verifiziert 05.12.2026)

- `configs/config.toml`: `format = "json"` für `[router.access_logs]`, `[policy_engine.logging]`, `[controller.logging]`
- `docker compose --profile logging up -d` → **OpenSearch Dashboards :5601**
- Index `gateway-logs-<datum>`, echte Zugriffszeilen mit `respCd` **401 / 200 / 429**, Komponente `gateway-runtime` (05.12.2026 verifiziert)
- **Problem tracked (06.12.2026):** Fluent Bit ohne Offset-DB → doppelte Re-ingestation des Docker-Backlog bei jedem (Re)Start (~250 Mio. Duplikat-Docs), OOM der OpenSearch (512m → 1g → 2g Heap). Fix: `DB /fluent-bit/state/flb_tail.db`, Volume `fluent-bit-db`, `Ignore_Older 1h`, `trace_output Off`; beide Indizes gelöscht, frischer Bestand ab 06.12.2026.

### 5. Tracing (verifiziert 05.12.2026)

- `[tracing]`-Block in `configs/config.toml` (Endpoint `otel-collector:4317`), `docker compose --profile tracing up -d`
- Jaeger zeigt Services `router` und `policy-engine`, Spans u. a. `policy.request.api-key-auth`, `policy.request.basic-ratelimit`
- Eingehendes W3C-`traceparent` wird übernommen

## Use Case 2 – Swiss Transport API (komplex)

### 1. RestApi anlegen

`RestApi` **`swiss-transport-api-v1.0`**, Context `/transports/v1.0`, Upstream `https://transport.opendata.ch/v1`. Installiert: `ap gateway apply --file uc2-api.yaml` → RestApi deployed.

Operationen: `GET /connections`, `GET /locations`, `GET /connections-xml`.

### 2. JWT Auth und Subscription Validation anwenden

Policies (global angehängt):

- `jwt-auth` v1 – Bearer-Token (JWT via Key Manager, Issuer konfiguriert im `uc2-setup.sh`; im Demo-Setup **RS256**, Demo-Issuer)
- `subscription-validation` v1 – Header `Subscription-Key`

**Wichtig – jwt-auth braucht den Key Manager im Gateway, nicht in der RestApi:**
Die Policy `jwt-auth` v1 liest die Key Manager aus der Gateway-Konfiguration `configs/config.toml` (im Container gemountet als `/etc/policy-engine/config.toml`), nicht aus den `systemParameters` der RestApi. Fehlt der Block, werden die Routen beim Deploy übersprungen – UC2 antwortet mit **404**, und der Policy-Engine-Log meldet `no such key: jwtauth_v1`.

```toml
[policy_configurations.jwtauth_v1]

[[policy_configurations.jwtauth_v1.keymanagers]]
name = "DemoIssuer"
issuer = "demo-issuer-001"

[policy_configurations.jwtauth_v1.keymanagers.jwks.local]
inline = """
<Inhalt von transport-public.pem>
"""
```

Nach der Anpassung den Gateway-Runtime-Container neu starten (z. B. `docker compose restart gateway-runtime`) und ca. 60 Sekunden warten, bis Envoy die Listener neu initialisiert hat – vorher liefern Requests `Connection reset by peer`. Danach greift `jwt-auth` wie erwartet.

### 3. Partner-Plan und Subscription

- Subscription-Plan **`Partner`**, 60 Requests / Minute – aktiv
- Demo-Subscription auf den `Partner`-Plan – aktiv

### 4. Testfolge (verifiziert 05.12.2026)

| Credential | Ergebnis |
|---|---|
| kein Credential | **401** |
| JWT, kein Subscription-Key | **403** („Subscription required for this API: no subscription token or application identity provided“) |
| JWT + gültiger Subscription-Key | **200** (echter Transport-Payload) |
| JWT + ungültiger Subscription-Key | **403** |
| `/locations?query=St. Gallen` | **200** |

### 5. `/connections-xml` – Request Rewrite + JSON/XML Mediator

GET `/connections-xml` ist kein echter Upstream-Pfad; der Payload kommt von `/connections` als JSON, die Antwort soll aber XML sein.

Auf Resource-Ebene (nur für `/connections-xml`):

- **`request-rewrite` v1** – `pathRewrite: { type: ReplaceFullPath, replaceFullPath: /connections }`
- **`json-xml-mediator` v1** – `upstreamPayloadFormat: json`, `downsteamPayloadFormat: xml` (der `downsteam`-Schreibfehler ist kein Tippfehler – das ist der echte Parametername im Policy-Schema des Gateways)

Angewendet mit `ap gateway apply --file uc2-api-xml.yaml` (Exit 0, „RestApi updated successfully“).

| Test | Ergebnis |
|---|---|
| ohne Credential | **401** |
| JWT ohne Subscription-Key | **403** |
| JWT + ungültiger Key | **403** |
| JWT + gültiger Key | **200 `application/xml`** (ca. 11,5 KB, gültiges XML) |

Nach dem `apply` zeigt die Route für wenige Sekunden 404, bis der Router re-synct – danach greifen die Policies wie erwartet.

## API Portal and MCP Hub 1.0.0

Das Standalone-Portal (separat vom Gateway) zeigt, was ein Konsument sieht. Es wird **nicht** von der Cloud-URI geöffnet – es ist eine eigene GitOps-Pipeline.

### 1. Installation

```sh
curl -sLO https://github.com/wso2/api-platform/releases/download/api-portal%2Fv1.0.0/wso2apip-api-portal-1.0.0.zip
unzip wso2apip-api-portal-1.0.0.zip
cd wso2apip-api-portal-1.0.0/scripts
./setup.sh            # Self-Signed-TLS, Admin-User + bcrypt-Passwort in api-platform.env
docker compose up -d
```

- UI: `https://localhost:9543/api-portal/default/views/default`
- Health: `curl -k https://localhost:9243/health` → `{"status":"ok"}`

**Warum ZIP und nicht direkt Images?** Beides existiert und ist nicht gegeneinander austauschbar:

- Die **Runtime-Images liegen öffentlich auf GHCR** (`ghcr.io/wso2/api-platform/api-portal:1.0.0`, `platform-api:0.16.0`, `ai-workspace:1.0.0`, plus `postgres:16`) – Docker zieht sie beim `compose up`.
- Das **ZIP ist nicht das Produkt**, sondern ein vorkonfiguriertes Compose-Setup: der `docker-compose.yaml` zeigt auf diese GHCR-Tags, `setup.sh` erzeugt das Self-Signed-TLS, hasht das Admin-Passwort und initialisiert die DB.
- **Images = wie es läuft. ZIP = wie WSO2 das vorbereitet** – und der einzig von den Docs vorgesehene Quickstart-Pfad.
- Für Production heisst dasselbe: dieselben Images auf einer VM oder in Kubernetes (Deployment-Guides der Docs), dazu echte Zertifikate und OIDC statt Basic Auth. Eine selbst gestrickte Compose-Datei gegen die GHCR-Tags funktioniert technisch, ist aber von den Docs nicht vorgesehen.

### 2. Publish (GitOps-Flow)

```sh
TOKEN=$(curl -sk -X POST https://localhost:9243/api/portal/v0.9/auth/login \
  -d "username=<admin>&password=<pass>" | jq -r .token)
curl -sk -X POST https://localhost:9543/api-portal/api/v0.9/apis \
  -H "Authorization: Bearer $TOKEN" \
  -F "metadata=@api.yaml;type=application/yaml" \
  -F "definition=@definition.yaml;type=application/octet-stream"
```

Das Portal baut danach die View aus den YAML-Files neu (Rebuild ca. 30–90 s). Im Demo-Aufbau liegen die Dateien unter `~/Documents/choreo-weg-b/api-portal/uc2-portal/` (bewusst ausserhalb des Repos).

### 3. Verifiziert am 05.12.2026

- Bundled Sample **reading-list-api v1.0** aus den Portal-Samples publiziert (am 07.12.2026 wieder entfernt)
- UC2 als **transport-api-v1.0** publiziert (Antwort `201`): `{name: "Swiss Transport API", version: "v1.0", status: "PUBLISHED"}`
- Portal-API bestätigt beide APIs `PUBLISHED` (`GET /api-portal/api/v0.9/apis`, count 2; am 07.12.2026 wieder auf count 1 zurückgeführt)
- Das Manifest-Endpunkt `transport.opendata.ch` ist für den Demo-Aufbau auf den internen Router-Pfad gesetzt – ausserhalb dieses Demo-Setups ist das Katalogeintrag, keine öffentliche URL
- **Hinweis (ehrlich):** die Tile-Anzeige im Browser wurde nicht abschliessend verifiziert; bestätigt ist der API-Status. Das Sample wurde am 07.12.2026 per REST-`DELETE` aus dem Katalog entfernt (count 1, nur noch `transport-api-v1.0`)
- **Manifest ergänzt (07.12.2026):** die Beschreibung trägt jetzt die Auth-Zeile (RS256 JWT, iss DemoIssuer + Subscription-Key, Partner-Plan 60/min) – metadata-only-`PUT`, HTTP 200

## Wichtige Lektionen aus UC1 und UC2

- **Das eigene Gateway ist die Control Plane.** Kein Konsolen-Klick, kein Token zur Cloud. `ap` ist die Fernbedienung; Retro = `git revert` + neuer `apply`.
- **`ap gateway apply` pusht Policies mit.** Policy-Änderungen greifen ohne Neustart.
- **Logs gehören dem eigenen Stack.** Sie sind kein Cloud-Feature und dürfen nie als solches präsentiert werden.
- **`context: /pfad/$version`** ist der Kontrakt; der Upstream steht im YAML, nicht im Proxy-Pfad.
- **`downsteamPayloadFormat`** (sic) ist der erwartete Parametername des JSON/XML-Mediator-Policies (im Policy-Schema des Gateways hinterlegt).
- **Policy-Engine-Images bündeln die Standard-Policies.** `jwt-auth`, `subscription-validation` usw. funktionieren, ohne dass etwas installiert wird.
- **XML braucht den Umweg.** `/connections-xml` ist ein Proxy-Pfad plus **Request Rewrite**; der Mediator wandelt nur das Format.
- **Tracing kostet nichts extra.** Ein `traceparent`-Header reicht, damit Spans entstehen.
- **Das Portal ist GitOps, nicht Konsole.** Publish = YAML in den Katalog + Rebuild; es gibt keinen „Publish“-Button für 1.0.0.
- **Am Demotag vorbereiten:** `docker compose ps`, `ap gateway health`, Port `:5601` offen, Sample-XMLs bereit.

## Backlog und offener Stand (Stand 07.12.2026)

Dieser Block trennt **belegt** von **offen** (in der Tradition von Unterseite 07).

### Verifiziert (echte Läufe gegen das Demo-Gateway)

- UC1: Gateway entpackt, `setup.sh`, `ap gateway health` → healthy; Open-Meteo als RestApi unter `/open-meteo/$version`; Policies `api-key-auth` + `basic-ratelimit`; ohne Key 401, mit Key 200, vier Aufrufe → 429.
- Logging: JSON-Format für Router-/Policy-Engine-/Controller-Logs; OpenSearch Dashboards :5601; Index `gateway-logs-2026.12.05` mit echten `respCd` 401/200/429.
- Tracing: Jaeger mit `router` und `policy-engine`, Spans pro Policy, `traceparent` übernommen.
- UC2: RestApi `swiss-transport-api-v1.0` deployed; `jwt-auth` + `subscription-validation`; `Partner`-Plan (60/Min) aktiv; Subscription aktiv.
- UC2-Testfolge: kein Credential 401 · nur Bearer 403 · Bearer + Subscription-Key 200 · ungültiger Key 403 · `/locations?query=` 200.
- `/connections-xml`: `request-rewrite` (ReplaceFullPath → `/connections`) + `json-xml-mediator` (JSON→XML) – Antwort **200 `application/xml`**.
- API Portal 1.0.0 installiert und gesund (`:9243/health` → ok); UC2 publiziert (API-bestätigt `PUBLISHED`); Sample entfernt (07.12.2026, count 1)
- Registration des Gateways in Cloud (EU): am 06.12.2026 getestet – Gateway stand auf *Active* (06.12.2026); Artefakt-Push der UC1/UC2-RestApis vom Control Plane abgelehnt (fehlende `gateway.api-platform.wso2.com/project-id`-Annotation); Sichtbarkeit/Read-only in der Konsole nicht verifiziert; weiterhin keine Cloud-Logs. Am 07.12.2026 wieder **getrennt**: Kontrollplane-Einträge im Gateway-Setup entfernt, Gateway danach sauber gesund, Konsole zeigt keine Gateways mehr, Registrierungs-Token gelöscht. Weg B läuft seither eigenständig.

### Offen / nicht bewiesen

- 429 für den `Partner`-Plan (60/Min) nie durchgespielt.
- Der `reading-list-api-v1.0`-Sample wurde am 07.12.2026 per REST-`DELETE` aus dem Katalog entfernt (count 1, nur `transport-api-v1.0`).
- UC2-Demo-Schlüsselpaar wurde im Verlauf des Abends per Ausgabe offen gelegt (siehe interne Notizen) – Rotation nach der Demo einplanen.
- XML-Beat: XML-Payload nur bis ~12 KB gesehen; grosse Dokumente ungetestet.
- Portal-View nicht browser-seitig Ende-zu-Ende abgenommen (API-Status bestätigt).
- Keine getimete Trockenlauf-Session mit Checkliste aus Unterseite 06.
- Registrierung in Cloud: am 07.12.2026 abgeschlossen getrennt (beidseitig) – kein Artefakt-Push, keine Konsolen-Sichtbarkeit, keine Cloud-Logs. Weg B steht für sich allein.
- Kein Update der Cloud-seitigen Confluence-Seiten bisher – UC1/UC2 gelten auf Weg A als dokumentierter Stand, Weg B ist hier dokumentiert.

### Was es für den Abschluss braucht

1. Rotation des UC2-Demo-Schlüsselpaars und des Confluence-Tokens.
2. Trockenlauf mit der Checkliste aus Unterseite 06.
3. Entscheidung, ob Weg B in die Bühnenstory als block-nachfolgender Nachweis kommt (aktuelle Seiten spiegeln die Weg-A-Story).

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe *Choreo Cloud - Demo → Sources*
