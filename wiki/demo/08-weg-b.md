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
- Gateway-Laufzeitzustand (RestApis via `ap` angewendet, Portal-Stand, Zertifikate, `.sub-token`, `transport-private.pem`) liegt auf dem Demo-Rechner unter `~/Documents/choreo-weg-b/uc2/` – **nicht** im Repo. Die credential-freien Artefakte sind im Repo unter `weg-b/uc2/` committed (`uc2-api.yaml`, `uc2-setup.sh`, `uc2-jwt.py`, `subscription-plan.yaml`).

### Container-Übersicht

Die Weg-B-Demo besteht aus zwei Compose-Stacks (Gateway und API Portal) plus einem optionalen Kubernetes-Pfad. Die Profil-Zeilen (tracing / logging / metrics) steuern, welche Zusatzdienste laufen.

**Gateway** (`wso2apip-api-gateway-1.2.0/docker-compose.yaml`):

| Dienst (Profil) | Image | Zweck |
|---|---|---|
| `gateway-controller` | `ghcr.io/wso2/api-platform/gateway-controller:1.2.0` | nimmt die `ap`-CRs entgegen, löst den gewünschten Zustand auf und pusht ihn via xDS an die Runtime (`:9090`) |
| `gateway-runtime` | `ghcr.io/wso2/api-platform/gateway-runtime:1.2.0` | eigentliche Proxy-Schicht (`:8080/:8081/:8443`); erzwingt `api-key-auth`, `basic-ratelimit`, `jwt-auth`, CORS und optionale Header |
| `otel-collector` (tracing) | `otel/opentelemetry-collector:0.112.0` | nimmt OTLP-Traces der Runtime entgegen, leitet sie an Jaeger weiter |
| `jaeger` (tracing) | `jaegertracing/all-in-one:1.76.0` | Span-Ansicht und API für die Policy-Kette (`:16686`, z. B. `api-key-auth`) |
| `opensearch` (logging) | `opensearchproject/opensearch:3.4.0` | speichert die Access-Log-Dokumente (Index `gateway-logs-YYYY.MM.DD`) |
| `opensearch-dashboards` (logging) | `opensearchproject/opensearch-dashboards:3.4.0` | UI für die Logs, Data View `gateway-logs-*` (`:5601`) |
| `fluent-bit` (logging) | `fluent/fluent-bit:4.2.1` | liest die Docker-Container-Logs und schreibt sie nach OpenSearch |
| `prometheus` / `grafana` (metrics) | `prom/prometheus:v3.3.1` / `grafana/grafana:latest` | Metrics-Profil; für die Demo nicht aktiviert (kein Pull/Start) |

**API Portal** (`api-portal/wso2apip-api-portal-1.0.0/docker-compose.yaml`):

| Dienst | Image | Zweck |
|---|---|---|
| `platform-api` | `ghcr.io/wso2/api-platform/platform-api:0.16.0` | Backend des Portals; hält die API-Definitionen (`:9243`) |
| `api-portal` | `ghcr.io/wso2/api-platform/api-portal:1.0.0` | das Portal, das die Konsumenten sehen (UI `:9543`, GitOps-Source aus dem UC2-Portal-Verzeichnis) |

Der k3d-Pfad (`k3d-demo-server-0`, `k3d-demo-serverlb`, `:8082/:8444`) ist die Kubernetes-Alternative zum Docker-Compose-Lauf, nicht Teil des Docker-Demos. Im Demo-Scope aktiv: controller, runtime, tracing (jaeger, otel-collector), logging (opensearch, opensearch-dashboards, fluent-bit) sowie der API Portal. Metrics (prometheus, grafana) bleibt deaktiviert.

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
- Data View `gateway-logs-*` (Timestamp `@timestamp`) angelegt 06.12.2026; Index `gateway-logs-YYYY.MM.DD` (frischer Bestand ab 06.12.2026; ca. 137k Zugriffszeilen am 06.12.2026); echte Zugriffszeilen im Feld `log` (u. a. `401` / `200` / `429`); Komponente `gateway-runtime`
- **Problem tracked (06.12.2026):** Fluent Bit ohne Offset-DB → doppelte Re-ingestation des Docker-Backlog bei jedem (Re)Start (~250 Mio. Duplikat-Docs), OOM der OpenSearch (512m → 1g → 2g Heap). Fix: `DB /fluent-bit/state/flb_tail.db`, Volume `fluent-bit-db`, `Ignore_Older 1h`, `trace_output Off`; beide Indizes gelöscht, frischer Bestand ab 06.12.2026.
- **Data View anlegen** in Dashboards :5601: Stack Management → Data views → Create data view → Name `gateway-logs-*`, Timestamp `@timestamp` → Create. Dann Discover → Zeitraum z. B. `Last 24 hours` → Suche im Feld `log` (z. B. `401`, `"GET /open-meteo"`); Komponente filtern, z. B. `component : *gateway-runtime*`. Von aussen nur per SSH-Tunnel: `ssh -L 5601:localhost:5601 <demo-host>`.
- **Data View per API anlegen** (ohne Browser; so beim Erst-Setup 06.12.2026 gemacht). Auf dem Demo-Gateway:

  ```sh
  curl -sS -X POST "http://localhost:5601/api/saved_objects/index-pattern" \
    -H "osd-xsrf: true" -H "Content-Type: application/json" \
    -d '{"attributes":{"title":"gateway-logs-*","timeFieldName":"@timestamp","name":"gateway-logs-*"}}'
  ```

  Antwort enthält `"type":"index-pattern"` und eine `id`. Prüfen (HTTP 200 heisst: Data View existiert):

  ```sh
  curl -sS "http://localhost:5601/api/saved_objects/index-pattern/<id>"
  ```

  Am 06.12.2026 auf dem Demo-Gateway mit genau diesen Befehlen angelegt; `gateway-logs-2026.12.06` enthielt danach ~137k Zugriffszeilen. Wichtig: Zugriffszeilen stehen im Feld `log` (Text), nicht in einem numerischen `respCd` — es gibt kein `respCd`-Feld.
- **Demo-Dashboard „Weg B — API Platform Demo“** (angelegt 07.12.2026, Dashboard-ID `5ca76090-f18a-11f1-9da7-854e0e85a744`): zeigt die Zugriffszahlen der letzten 24 h – drei Metric-Panels (`Weg B 401 (letzte 24h)`, `Weg B 200 (letzte 24h)`, `Weg B 429 (letzte 24h)`; Lucene-Abfragen `log:401` / `log:200` / `log:429`, Count-Aggregation) sowie ein Liniendiagramm „Weg B Requests nach Zeit“ (Count + `date_histogram` auf `@timestamp`). In OpenSearch Dashboards: App **Dashboards** → suchen/wählen „Weg B — API Platform Demo“. Hinweis: Dashboards cached die Navigation – ein bereits offenes Browser-Fenster zeigt das neue Dashboard nicht, ein Reload ist nötig. Von aussen nur per SSH-Tunnel: `ssh -L 5601:localhost:5601 <demo-host>` — niemals per LAN-IP.
- **Dashboard per API erstellt** (07.12.2026): pro Panel ein `POST /api/saved_objects/visualization` (drei Metric-Panels + Liniendiagramm), danach ein `POST /api/saved_objects/dashboard` mit `references` und PanelsJSON-Grid (obere Reihe 3 × Metric, Liniendiagramm darunter; `useMargins: true`). Durchgeführt via `python3` + `urllib` auf dem Demo-Gateway – keine Credentials im Repo. Die Zählung der Zugriffszeilen nutzt das Textfeld `log` (z. B. `log:401`) — es gibt kein `respCd`-Feld.
- **Weg B Demo-Dashboard per API nachbauen** (07.12.2026; so entstanden die Live-Objekte — dieser Block ist der Nachbau-Plan und dokumentiert, wie sie erstellt wurden; keine erneute Ausführung auf dem Demo-Rechner):
  - Voraussetzungen: OpenSearch Dashboards `:5601` erreichbar (lokal oder via SSH-Tunnel `ssh -L 5601:localhost:5601 ghoulbel@<demo-host>`); Data View `gateway-logs-*` vorhanden (Zeitstempel-Feld `@timestamp`; die am 06.12.2026 angelegte Data View hat die ID `d93af7d0-f189-11f1-9da7-854e0e85a744` — auf anderen Maschinen eigene ID verwenden; anlegen siehe vorheriger Block).
  - Alle Schritte sind reine `saved_objects`-POSTs gegen `http://localhost:5601` mit Header `osd-xsrf: true`; kein Browser nötig — ein schlichtes python3+urllib-Skript genügt.
  - Aufruf (auf dem Demo-Gateway oder lokal via Tunnel):

    ```sh
    python3 create_weg_b_dashboard.py
    ```

    Speichere das Skript als `create_weg_b_dashboard.py`. Das Skript prüft zuerst die Data View und bricht laut mit `Data View nicht gefunden …` ab, falls sie fehlt:

    ```python3
    #!/usr/bin/env python3
    import json, sys, urllib.request

    BASE = "http://localhost:5601"
    IPID = "d93af7d0-f189-11f1-9da7-854e0e85a744"  # Data View gateway-logs-*

    def api(method, path, payload=None):
        data = json.dumps(payload).encode() if payload is not None else None
        req = urllib.request.Request(BASE + path, data=data, method=method,
            headers={"osd-xsrf": "true", "Content-Type": "application/json"})
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read())

    try:  # Data View muss existieren, sonst laut abbrechen
        api("GET", f"/api/saved_objects/index-pattern/{IPID}")
    except Exception:
        sys.exit("Data View nicht gefunden …")

    def vis(title, vtype, query, aggs, params):
        vis_state = {"title": title, "type": vtype, "aggs": aggs, "params": params}
        search = {"index": IPID,
                  "query": {"language": "lucene", "query": query},
                  "filter": []}
        return {"attributes": {
            "title": title,
            "visState": json.dumps(vis_state),
            "uiStateJSON": "{}",
            "description": "",
            "version": 1,
            "kibanaSavedObjectMeta": {"searchSourceJSON": json.dumps(search)}},
            "references": [{"name": "kibanaSavedObjectMeta.searchSourceJSON.index",
                            "type": "index-pattern", "id": IPID}]}

    COUNT = {"id": "1", "enabled": True, "type": "count", "schema": "metric", "params": {}}
    METRIC = {"type": "metric", "addTooltip": True, "addLegend": False,
              "metric": {"percent": True}}
    ids = []
    for code in ("401", "200", "429"):
        title = f"Weg B {code} (letzte 24h)"
        out = api("POST", "/api/saved_objects/visualization",
                  vis(title, "metric", f"log:{code}", [COUNT], METRIC))
        ids.append(out["id"])

    line_aggs = [COUNT,
        {"id": "2", "enabled": True, "type": "date_histogram", "schema": "segment",
         "params": {"field": "@timestamp", "min_doc_count": 0,
                    "interval": "auto", "customLabel": "Zeit"}}]
    line_params = {"type": "line", "addTooltip": True, "addLegend": False}
    out = api("POST", "/api/saved_objects/visualization",
              vis("Weg B Requests nach Zeit", "line", "*", line_aggs, line_params))
    ids.append(out["id"])

    grid = [
        {"version": "8.11.0", "panelIndex": "1", "gridData": {"x": 0, "y": 0, "w": 16, "h": 8, "i": "1"}, "panelRefName": "panel_1"},
        {"version": "8.11.0", "panelIndex": "2", "gridData": {"x": 16, "y": 0, "w": 16, "h": 8, "i": "2"}, "panelRefName": "panel_2"},
        {"version": "8.11.0", "panelIndex": "3", "gridData": {"x": 32, "y": 0, "w": 16, "h": 8, "i": "3"}, "panelRefName": "panel_3"},
        {"version": "8.11.0", "panelIndex": "4", "gridData": {"x": 0, "y": 8, "w": 48, "h": 14, "i": "4"}, "panelRefName": "panel_4"}]
    dash = api("POST", "/api/saved_objects/dashboard", {"attributes": {
        "title": "Weg B — API Platform Demo",
        "description": "Zugriffszahlen und Request-Rate des Weg-B-Gateways",
        "panelsJSON": json.dumps(grid),
        "optionsJSON": "{\"useMargins\":true,\"hidePanelTitles\":false}",
        "timeRestore": False, "version": 1},
        "references": [{"name": f"panel_{i + 1}", "type": "visualization", "id": vid}
                       for i, vid in enumerate(ids)]})
    print("visualization ids:", ids)
    print("dashboard id:", dash["id"])
    ```

    Die Visualisierungen matchen das Textfeld `log` der Zugriffszeilen (Lucene, z. B. `log:401` — Substring-/Term-Treffer auf analysiertem Text), nicht ein numerisches Statusfeld. Die Metric-Panels nutzen eine `count`-Aggregation; das Liniendiagramm `Weg B Requests nach Zeit` zählt mit `date_histogram` auf `@timestamp`. Das Skript druckt die vier Visualization-IDs und die Dashboard-ID aus (IDs unterscheiden sich bei jedem Lauf).
  - Verifikation:
    - `curl -sS http://localhost:5601/api/saved_objects/dashboard/<id>` → HTTP 200, `panelsJSON` enthält 4 Panels;
    - `curl -sS http://localhost:5601/api/saved_objects/visualization/<id>` → HTTP 200 (pro Visualization, n=4);
    - Dashboard öffnen via `http://localhost:5601/app/dashboards#/view/<id>`; bereits offene SPA-Tabs laden den alten Stand — hart reloaden (F5 / Strg+R); von aussen nur via SSH-Tunnel.
  - Cleanup/Rollback:
    - `curl -sS -X DELETE -H "osd-xsrf: true" http://localhost:5601/api/saved_objects/dashboard/<id>` → HTTP 200 oder 204;
    - `curl -sS -X DELETE -H "osd-xsrf: true" http://localhost:5601/api/saved_objects/visualization/<id>` (n=4) → HTTP 200 oder 204;
    - Erneuter Lauf erzeugt neue IDs (kein Idempotenz-Schutz, keine Duplikat-Erkennung) — bei einem Re-Run vorher die alten Objekte löschen.
  - **Erwartungen korrigieren:** Es gibt kein `respCd`-Feld — die Zählungen sind Term-Treffer (`log:401` etc.) auf dem Textfeld `log` des Index `gateway-logs-*`; die Zahlen können deshalb höher sein als echte 401-Antworten.

### 5. Tracing (verifiziert 05.12.2026)

- `[tracing]`-Block in `configs/config.toml` (Endpoint `otel-collector:4317`), `docker compose --profile tracing up -d`
- Jaeger zeigt Services `router` und `policy-engine`, Spans u. a. `policy.request.api-key-auth`, `policy.request.basic-ratelimit`
- Eingehendes W3C-`traceparent` wird übernommen

**Tracing per curl nachweisen** (**06/07.12.2026** live verifiziert):

- **Step 1 – Traceparent erzeugen:** `TRACE_ID=$(openssl rand -hex 16)` (32 Hex), `SPAN_ID=$(openssl rand -hex 8)` (16 Hex), `TRACEPARENT="00-${TRACE_ID}-${SPAN_ID}-01"` — `00` = Version, `01` = sampled.
- **Step 2 – Request senden:** `curl -sk -H "traceparent: $TRACEPARENT" -H "API-Key: <plaintext>" "https://localhost:8443/open-meteo/v1.0/forecast?latitude=47.42&longitude=9.37&current_weather=true" -w "\nHTTP:%{http_code}\n"` — ein 401 (kein Key) deckt bereits die Policy-Kette ab; `-w` zeigt nur den Status, nicht den Body.
- **Kurz warten (2–5 s):** der `[tracing]`-Block in `configs/config.toml` exportiert via otel-collector (`:4317`) mit `batch_timeout = "1s"`, `insecure = true`.
- **Step 3 – Lookup:** Browser Jaeger `:16686` (remote nur per SSH-Tunnel `ssh -L 16686:localhost:16686 <demo-host>`), oder HTTP API `curl -s http://localhost:16686/api/traces/$TRACE_ID`. Ebenso `curl -s http://localhost:16686/api/services` (listet `policy-engine`, `router`) und `curl -s "http://localhost:16686/api/traces?service=router&limit=5"`.
- **Was auftaucht** (live 2026-12-07, 401 ohne Key — Trace-ID `9aec5457fa663efb7b6df8e6218201d6`): genau 4 Spans, alle `policy-engine`: `external_processing.process`, `policy.request.wso2_apip_sys_analytics`, `policy.request.api-key-auth`, `external_processing.process_request_headers`. **Pfade via 401 short-circuit:** Router-Spans entstehen erst mit gültigem Key (belegt 05.12.2026: Services `router` und `policy-engine`) — auf dem 07.12.2026-Lauf waren keine Router-Spans zu sehen.
- Ein `traceparent`-Header pro Curl — nichts weiter nötig; die Demo kann die komplette Policy-Kette als Spans zeigen.

## Use Case 2 – Swiss Transport API (komplex)

UC2 zeigt die erweiterte Policy-Kette: JWT-Authentifizierung plus Subscription-Validation plus eine XML-Variante derselben API. Durchgängig verifiziert am 05./06.12.2026 gegen das Standalone-Gateway (`:8443`, self-signed) – jeder Schritt nennt *was* zu tun ist, *wie* es geht und woran du erkennst, dass es geklappt hat.

### 1. Voraussetzungen und Gateway aufsetzen

- Gateway installiert und CLI verbunden wie in Use Case 1, Schritte 1–2: `docker compose up -d`, `ap gateway add --display-name demo --server http://localhost:9090 --auth basic`, `ap gateway use --display-name demo`, `ap gateway health` → **healthy**.
- Demo-Rechner: `~/Documents/choreo-weg-b/uc2/` – dort liegen die maschinen-lokalen UC2-Artefakte (Keypair, `.sub-token`, `subscription.yaml`). Credential-frei im Repo: `weg-b/uc2/` (`uc2-api.yaml`, `uc2-setup.sh`, `uc2-jwt.py`, `subscription-plan.yaml`).

### 2. JWT-Keypair erzeugen

Einmal pro Demo-Setup:

```sh
cd ~/Documents/choreo-weg-b/uc2
openssl genrsa -out transport-private.pem 2048
openssl rsa -in transport-private.pem -pubout -out transport-public.pem
```

Der private Key bleibt lokal (chmod 600) und wird **nie** committet; nur der öffentliche Key geht als JWKS in das Gateway (siehe Schritt 4). `uc2-jwt.py` signiert damit Test-Tokens (RS256, `iss demo-issuer-001`, `sub demo-user`, `scope read`, 1 h TTL).

### 3. RestApi anlegen und anwenden

`RestApi` **`swiss-transport-api-v1.0`**, Context `/transports/v1.0`, Upstream `https://transport.opendata.ch/v1`:

```sh
ap gateway apply --file uc2-api.yaml
```

Erwartet: `ap gateway rest-api list` zeigt `swiss-transport-api-v1.0` im Zustand **`deployed`**. Operationen: `GET /connections`, `GET /locations`, `GET /connections-xml`.

Policies (global angehängt):

- `jwt-auth` v1 – Bearer-Token (JWT via Key Manager, Issuer konfiguriert; im Demo-Setup **RS256**, Demo-Issuer)
- `subscription-validation` v1 – Header `Subscription-Key`

### 4. Key Manager im Gateway konfigurieren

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

### 5. Plan und Subscription anlegen

Der Subscription-Token ist **opak und selbst gewählt** – das Gateway vergibt ihn nicht. Er entsteht in drei Schritten:

```sh
# a) Token selbst ziehen (64 Hex-Zeichen, ~256 Bit; secrets statt /dev/urandom-Handarbeit)
python3 -c 'import secrets; print(secrets.token_hex(32))' > ~/Documents/choreo-weg-b/uc2/.sub-token
chmod 600 ~/Documents/choreo-weg-b/uc2/.sub-token
```

```yaml
# b) subscription.yaml schreiben – Token mit API und Plan verknüpfen
#    (Datei maschinen-lokal, enthält den Token im Klartext → nie ins Repo)
apiVersion: gateway.api-platform.wso2.com/v1
kind: Subscription
metadata:
  name: demo-transport-partner
spec:
  apiId: swiss-transport-api-v1.0      # ← Verknüpfung zur API: genau diese Zeichenkette
  subscriptionPlanId: <Plan-UUID>      # aus `ap gateway subscription-plan list` (Partner, 60/Min)
  status: ACTIVE
  subscriptionToken: <Inhalt von .sub-token>
```

```sh
# c) Anwenden
ap gateway subscription-plan create --file subscription-plan.yaml
ap gateway subscription create --file subscription.yaml
```

Wie die Verknüpfung wirkt: der CR deklariert „Token X berechtigt für `apiId` Y auf Plan Z“. `ap gateway subscription create` registriert genau das im Gateway-Store; die Policy `subscription-validation` (Header `Subscription-Key`, auf der RestApi global) prüft bei jedem Request dagegen – Treffer mit Status ACTIVE → weiter, sonst **403**. Der Token ist kein JWT, hat keine Claims und keinen Ablauf; er bleibt gültig, bis die Subscription gelöscht oder mit neuem Token neu angelegt wird (Rotation: neuen Token ziehen, CR updaten, `delete`/`create`).

Erwartet: `ap gateway subscription-plan list` → `Partner · 60/Min · ACTIVE`; `ap gateway subscription list` → STATUS **ACTIVE**.

### 6. Was du danach siehst – Testfolge (verifiziert 05./06.12.2026)

Kurzprüfung des Standes (Demo-Rechner):

```sh
ap gateway health                   # healthy
ap gateway rest-api list            # swiss-transport-api-v1.0 · deployed
ap gateway subscription list        # STATUS ACTIVE
ap gateway subscription-plan list   # Partner · 60/Min · ACTIVE
```

Test-Variablen setzen (JWT live, 1 h gültig; Token-Datei lokal, chmod 600 – nie in Logs/Chat):

```sh
JWT=$(python3 ~/Documents/choreo-weg-b/uc2/uc2-jwt.py)
SUB_TOKEN=$(cat ~/Documents/choreo-weg-b/uc2/.sub-token)
```

Testfolge (alle gegen `https://localhost:8443`, self-signed → `-k`):

```sh
# 1) kein Credential                     → 401
curl -sk -o /dev/null -w '%{http_code}\n' \
  "https://localhost:8443/transports/v1.0/connections?from=St.%20Gallen&to=Z%C3%BCrich&limit=4"
# 2) nur JWT (kein Subscription-Key)     → 403
curl -sk -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $JWT" \
  "https://localhost:8443/transports/v1.0/connections?from=St.%20Gallen&to=Z%C3%BCrich&limit=4"
# 3) JWT + gültiger Subscription-Key     → 200 + JSON-Payload
curl -sk -w '\nHTTP:%{http_code}\n' -H "Authorization: Bearer $JWT" -H "Subscription-Key: $SUB_TOKEN" \
  "https://localhost:8443/transports/v1.0/connections?from=St.%20Gallen&to=Z%C3%BCrich&limit=4"
# 4) JWT + ungültiger Subscription-Key   → 403
curl -sk -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $JWT" -H "Subscription-Key: $(openssl rand -hex 32)" \
  "https://localhost:8443/transports/v1.0/connections?from=St.%20Gallen&to=Z%C3%BCrich&limit=4"
# 5) Stations-Suche                      → 200
curl -sk -w '\nHTTP:%{http_code}\n' -H "Authorization: Bearer $JWT" -H "Subscription-Key: $SUB_TOKEN" \
  "https://localhost:8443/transports/v1.0/locations?query=Z%C3%BCrich&limit=5"
# 6) XML-Variante                        → 200 application/xml
curl -sk -o /dev/null -w '%{http_code} %{content_type}\n' -H "Authorization: Bearer $JWT" -H "Subscription-Key: $SUB_TOKEN" \
  "https://localhost:8443/transports/v1.0/connections-xml?from=St.%20Gallen&to=Z%C3%BCrich&limit=4"
```

| Credential | Ergebnis |
|---|---|
| kein Credential | **401** |
| JWT, kein Subscription-Key | **403** („Subscription required for this API: no subscription token or application identity provided“) |
| JWT + gültiger Subscription-Key | **200** (echter Transport-Payload) |
| JWT + ungültiger Subscription-Key | **403** |
| `/locations?query=St. Gallen` | **200** |
| `/connections-xml` | **200 `application/xml`** (ca. 11,5 KB, gültiges XML) |

**Nach dem Lauf: wo was auftaucht**

- **Logs:** OpenSearch `gateway-logs-*` (Dashboards `:5601`) – Zugriffszeilen mit `401`/`403`/`200` im Feld `log`
- **Traces:** Jaeger `:16686` – mit `traceparent: 00-…-01` pro Curl; Spans `policy.request.jwt-auth`, `policy.request.subscription-validation`
- **Portal:** `transport-api-v1.0` steht auf PUBLISHED

**Demo-Melodie:** 401 → 403 → 200 – drei Minuten, die die Policy-Kette erklären, ohne Cloud.

### 7. `/connections-xml` – Request Rewrite + JSON/XML Mediator

GET `/connections-xml` ist kein echter Upstream-Pfad; der Payload kommt von `/connections` als JSON, die Antwort soll aber XML sein.

Auf Resource-Ebene (nur für `/connections-xml`):

- **`request-rewrite` v1** – `pathRewrite: { type: ReplaceFullPath, replaceFullPath: /connections }`
- **`json-xml-mediator` v1** – `upstreamPayloadFormat: json`, `downsteamPayloadFormat: xml` (der `downsteam`-Schreibfehler ist kein Tippfehler – das ist der echte Parametername im Policy-Schema des Gateways)

Konsolidiert in `uc2-api.yaml` (früher separate Datei `uc2-api-xml.yaml`) – ein einziger `ap gateway apply --file uc2-api.yaml` legt die API vollständig an, inklusive dieser Route.

| Test | Ergebnis |
|---|---|
| ohne Credential | **401** |
| JWT ohne Subscription-Key | **403** |
| JWT + ungültiger Key | **403** |
| JWT + gültiger Key | **200 `application/xml`** (ca. 11,5 KB, gültiges XML) |

Nach dem `apply` zeigt die Route für wenige Sekunden 404, bis der Router re-synct – danach greifen die Policies wie erwartet.

### 8. Monitoring und Tracing

- **Monitoring und Data View:** siehe Use Case 1, Schritt 4 (`gateway-logs-*`, Anlage per Browser oder API; Zugriffszeilen im Feld `log`, es gibt kein `respCd`-Feld).
- **Tracing:** siehe Use Case 1, Schritt 5 (`traceparent`-Header, Jaeger `:16686`).
- UC2-spezifisch sichtbar: Spans `policy.request.jwt-auth` und `policy.request.subscription-validation`; 401-Requests short-circuiten in der Policy-Engine (Router-Spans erst mit gültigem JWT+Key-Paar).

### 9. Ehrlich offen (nicht bewiesen)

- **429 für den `Partner`-Plan (60/Min) ist nicht durchgespielt** – 429 wurde bisher nur lokal bei UC1 (`basic-ratelimit` 3/Min) verifiziert. Ein 61er-Burst verbrennt die Quote (`stopOnQuotaReach`) – nur mit Absicht.
- Portal-Browser-End-to-End – nur API-Status (PUBLISHED) bestätigt.

## API Portal and MCP Hub 1.0.0

Das Standalone-Portal (separat vom Gateway) zeigt, was ein Konsument sieht. Es wird **nicht** von der Cloud-URI geöffnet – es ist eine eigene GitOps-Pipeline. Wie bei UC1 gilt: jeder Schritt nennt *was*, *wie* und woran du erkennst, dass es geklappt hat. Wichtig vorab: **Es gibt keinen Gateway→Portal-Sync.** Jede API muss einzeln ins Portal publiziert werden – der Katalog zeigt genau die explizit publizierten APIs (aktuell UC2 `transport-api-v1.0` und UC1 `open-meteo-api-v1.0`, beide `PUBLISHED`).

### 1. Portal aufsetzen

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

### 2. Eigene API ins Portal aufnehmen (Schritt für Schritt)

Ablage der Dateien: `~/Documents/choreo-weg-b/api-portal/<name>/` (bewusst ausserhalb des Repos). Vorlage ist das verifizierte `uc2-portal/` (UC2). Pro API brauchst du **zwei** Dateien:

**a) `api.yaml` – Portal-Metadaten** (was im Katalog/Tile steht):

```yaml
apiVersion: api-portal.api-platform.wso2.com/v1
kind: RestApi
metadata:
  name: transport-api-v1.0          # Referenzname im Katalog
spec:
  type: REST
  displayName: Swiss Transport API
  version: v1.0
  description: "…Auth: RS256 JWT (iss DemoIssuer) + Subscription-Key (Partner plan 60/min)."
  status: PUBLISHED
  referenceID: transport-api-v1.0
  tags: [uc2, swiss-transport, demo]
  labels: [default]
  agentVisibility: VISIBLE
  businessInformation:
    businessOwner: UC2 Demo
    businessOwnerEmail: uc2-demo@example.com
    technicalOwner: UC2 Demo
    technicalOwnerEmail: uc2-demo@example.com
  endpoints:
    sandboxUrl: http://<gateway-router>:8380/transports/v1.0
    productionUrl: http://<gateway-router>:8380/transports/v1.0
```

Hinweis: `endpoints.*Url` zeigen auf den **Router des Gateways** (Port 8380). Für den Demo-Aufbau ist der interne Router-Pfad gesetzt; ausserhalb dieses Setups ist das ein Katalogeintrag, keine öffentliche URL.

**b) `definition.yaml` – die OpenAPI-3.0-Spec der API** (was die Doku-Seite der API zeigt): Pfade, Parameter, Responses, `servers`. Vorlage `uc2-portal/definition.yaml`. (Nebenbei liegt dort `definition.portal.yaml` – eine fast identische Fassung mit zusätzlichem `openIdConnect`-securitySchemes-Block; unklare Redundanz, nicht aufgeräumt.)

### 3. Publizieren (GitOps-Flow)

```sh
TOKEN=$(curl -sk -X POST https://localhost:9243/api/portal/v0.9/auth/login \
  -d "username=<admin>&password=<pass>" | jq -r .token)   # <pass> aus api-platform.env – nie ins Repo
curl -sk -X POST https://localhost:9543/api-portal/api/v0.9/apis \
  -H "Authorization: Bearer $TOKEN" \
  -F "metadata=@api.yaml;type=application/yaml" \
  -F "definition=@definition.yaml;type=application/octet-stream"
```

Erwartet: HTTP **201** mit `{name: "…", version: "…", status: "PUBLISHED"}`. Das Portal baut danach die View aus den YAML-Files neu (**30–90 s**).

### 4. Verifizieren

```sh
curl -sk -H "Authorization: Bearer $TOKEN" https://localhost:9543/api-portal/api/v0.9/apis
```

Erwartet: `count` erhöht, Eintrag mit `status: PUBLISHED`. (Optional UI-Check: `https://localhost:9543/api-portal/default/views/default`.)

### 5. Aktualisieren und Entfernen

- **Metadata-only `PUT`** auf dieselbe API – so wurde am 07.12.2026 die Auth-Zeile (RS256 JWT + Subscription-Key, Partner 60/min) in die Beschreibung ergänzt (HTTP 200), ohne die Spec anzufassen.
- **`DELETE`** per REST auf die API-Ressource – so wurde am 07.12.2026 das mitgelieferte Sample `reading-list-api v1.0` entfernt (Katalog ohne Sample; aktuell count 2: UC1 + UC2).

### 6. Verifiziert und ehrlich offen

- UC2 als **transport-api-v1.0** publiziert am 05.12.2026 (`201`, `PUBLISHED`); UC1 als **open-meteo-api-v1.0** publiziert am 06.12.2026 (`201`, `PUBLISHED`). Katalog-Stand (live geprüft): **count 2, beide `PUBLISHED`**; das Sample `reading-list-api` wurde am 07.12.2026 per `DELETE` entfernt.
- `definition.yaml` und `api.yaml` liegen nur auf dem Demo-Rechner unter `api-portal/uc2-portal/` – nicht im Repo.
- **Nicht abschliessend verifiziert:** die Tile-Anzeige im Browser (bestätigt ist der API-Status über die REST-API); ebenso wenig ein End-to-End-Call des Konsumenten über das Portal.
- UC1 (`open-meteo-api-v1.0`) ist im Gateway deployed **und** seit 06.12.2026 im Portal publiziert (Artefakte `api-portal/uc1-portal/`, nur auf dem Demo-Rechner).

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
- Logging: JSON-Format für Router-/Policy-Engine-/Controller-Logs; OpenSearch Dashboards :5601; Data View `gateway-logs-*` (frischer Bestand ab 06.12.2026; Zugriffszeilen liegen im Feld `log`, u. a. mit `401` / `200` / `429`).
- Tracing: Jaeger mit `router` und `policy-engine`, Spans pro Policy, `traceparent` übernommen — **live nachgestellt 07.12.2026** (Trace per openssl, Lookup via `/api/traces/<id>`; 401-Pfad: 4 Spans `policy-engine`).
- UC2: RestApi `swiss-transport-api-v1.0` deployed; `jwt-auth` + `subscription-validation`; `Partner`-Plan (60/Min) aktiv; Subscription aktiv.
- UC2-Testfolge: kein Credential 401 · nur Bearer 403 · Bearer + Subscription-Key 200 · ungültiger Key 403 · `/locations?query=` 200.
- `/connections-xml`: `request-rewrite` (ReplaceFullPath → `/connections`) + `json-xml-mediator` (JSON→XML) – Antwort **200 `application/xml`**.
- API Portal 1.0.0 installiert und gesund (`:9243/health` → ok); UC2 publiziert (05.12.2026) und UC1 publiziert (06.12.2026) – beide API-bestätigt `PUBLISHED`; Sample entfernt (07.12.2026); Katalog count 2
- Registration des Gateways in Cloud (EU): am 06.12.2026 getestet – Gateway stand auf *Active* (06.12.2026); Artefakt-Push der UC1/UC2-RestApis vom Control Plane abgelehnt (fehlende `gateway.api-platform.wso2.com/project-id`-Annotation); Sichtbarkeit/Read-only in der Konsole nicht verifiziert; weiterhin keine Cloud-Logs. Am 07.12.2026 wieder **getrennt**: Kontrollplane-Einträge im Gateway-Setup entfernt, Gateway danach sauber gesund, Konsole zeigt keine Gateways mehr, Registrierungs-Token gelöscht. Weg B läuft seither eigenständig.

### Offen / nicht bewiesen

- 429 für den `Partner`-Plan (60/Min) nie durchgespielt.
- Der `reading-list-api-v1.0`-Sample wurde am 07.12.2026 per REST-`DELETE` aus dem Katalog entfernt (Katalog ohne Sample; aktuell count 2: UC1 + UC2).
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
