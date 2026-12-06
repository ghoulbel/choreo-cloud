<!-- confluence-id: 1431470154 -->
# 06 Setup, Checkliste, Grenzen

## Setup-Checkliste

Die Reihenfolge ist verbindlich: eine Person macht alles, jeder Verzug verschiebt alles danach.

| # | Was |
|---|---|
| 1 | Tenant prüfen (Trial: **1 Environment**, Gateway `Default`, **5 APIs**), Zugänge, Entscheidung Weg A oder B · **Agent Management aktiv?** (ohne das gibt es kein AI-Gateway, egal was wir später entscheiden) |
| 2 | Zwei OpenAPI-Dateien (3.x, mit `operationId`s und Beispielantworten): UC1 `/v1/forecast` → `api.open-meteo.com`, UC2 `/connections`, `/locations`, `/connections-xml` → `transport.opendata.ch`. **Kein Backend, kein Hosting** |
| 3 | Repo mit `openapi.yaml` (+ `.choreo/component.yaml`, falls Weg A) |
| 4 | API angelegt, API-Key erzeugt, **Build and Deploy** erfolgreich, 401/200 verifiziert |
| 5 | Rate Limit + Set Headers eingebaut und getestet (429 gesehen) |
| 6 | Portal + Theme-ZIP, zweite View, Publikation · **AI-Entscheid**: Agent Management im Tenant aktiv? Provider-Key getestet? → live oder Ausblick |
| 7 | Nur falls AI live: LLM-Provider + Guardrail + Token-Limit, ein Aufruf Ende-zu-Ende |
| 8 | Trockenlauf Ende-zu-Ende, Screenshots aller kritischen Zustände |
| 9 | Zweites Browserfenster: Portal · Test-Tab · Deploy-Status vorbereitet |
| 10 | Nur falls Weg B gezeigt wird: Gateway `gateway/v1.2.0` entpackt, `./scripts/setup.sh` gelaufen, beide Container Up, `ap gateway health` grün, UC1-`api.yaml` (Upstream `https://api.open-meteo.com/v1`), OpenSearch Dashboards :5601 geöffnet (Index `gateway-logs-*`) |

## Grenzen, die wir vorher kennen

| Grenze | Konsequenz |
|---|---|
| **1 Environment** im Trial | Keine Promotion vorführbar – nicht anmoderieren |
| **Kein Rollback** für API-Proxies | Nur neu deployen oder vorwärts promoten; Agent-Rollback gibt es, API-Rollback nicht |
| **Kein Design-Modus** im Portal | Theming ausschliesslich per ZIP |
| **Keine Monetarisierung** | Subscription-Pläne haben **kein Preisfeld** |
| **Keine CLI** für die Cloud-Control-Plane | Nicht „CLI-getrieben" sagen, während die Konsole gezeigt wird |
| **Custom Policies** nur auf einem selbst gebauten Gateway-Image | Cloud-Gateway und Standard-Image lehnen den Deploy ab (*Failed*) |
| **Logs / Insights im API-MVP nicht zugesichert** | Keine Gateway-Log-Demo versprechen; Evidenz nur über reproduzierbare Requests und Policies/Active-Status |

## Feasibility-Befund: Cloud only (Stand 05.12.2026)

**Zweck:** festhalten, was dieser Tenant heute wirklich kann – damit der Kunde nichts zugesagt bekommt, was wir auf der Bühne nicht zeigen können.

### Verifiziert funktioniert (Weg A, Cloud-managed, im Trial)

- APIs anlegen, absichern, **Build and Deploy**, Status **Active**.
- UC1 St. Gallen Weather: ohne API-Key **401** · mit API-Key **200** · Basic Rate Limit 3/min → 4. Aufruf **429**. Endpoint `https://api.open-meteo.com`, Ressource `/v1/forecast`, kein Rewrite.
- UC2 Swiss Transport API: ohne Bearer **401** · Bearer ohne Subscription **403** · Bearer + `Subscription-Key` **200**. JWT via ThunderID (`client_credentials`). Org-Subscription-Plan `Partner` 60 req/min. Subscription Validation. `/connections-xml` via Request Rewrite + JSON/XML Mediator (JSON→XML).
- Portal: Listing, Subscribe, View subscription / Subscription-Key kopieren.

### Nachweislich NICHT da (MVP-Tenant)

- **Observability → Logs** (API Management): dokumentierte Route nicht exponiert → „This route is not part of the API Platform MVP“.
- **Insights**: Route existiert, zeigt „Coming soon — We're building this feature right now“.
- **Konsole → `/organizations/…/logs`**: nur Runtime-Logs von Komponenten; Gateway-only-APIs wie UC1/UC2 haben keine Komponente und zeigen nichts. Keine Gateway-Log-Suche, kein Access/Activity-Filter, keine logbasierten Alerts.

### Evidenz-Ersatz auf der Bühne

Reproduzierbare Requests (`401`/`403`/`200`/`429`), Policies-Seite, Active-Deployment-Status, Portal Subscribe/View subscription, XML-Ausgabe. Details: Unterseite 03.

### Weg B – der echte Monitoring-Block (Stand 05.12.2026: verifiziert)

Self-hosted Gateway + Docker Compose liefert eigene Observability. Dieser Demo-Rechner hat UC1 darauf **tatsächlich** gebaut und gemessen:

- **Gateway:** `gateway/v1.2.0` (open source, `github.com/wso2/api-platform`, Apache-2.0) entpackt, `./scripts/setup.sh` → AES-256-Key, Listener-Zertifikat, Admin-Credentials (einmalig angezeigt, nicht weitergegeben).
- **`ap` CLI v0.9.3** installiert; `ap gateway add --server http://localhost:9090 --auth basic` → `ap gateway health` → **healthy**.
- **UC1 als `RestApi`** (`/open-meteo/$version`, upstream `https://api.open-meteo.com/v1`): Policies `api-key-auth` (Header `API-Key`) + `basic-ratelimit` (3/Minute) → ohne Key **401**, mit Key **200**, vier schnelle Aufrufe **429**.
- **Logging:** `[controller.logging]` / `[policy_engine.logging]` / `[router.access_logs] format = "json"` + `docker compose --profile logging up -d` → **OpenSearch Dashboards :5601**. `respCd` 401/200/429 am 05.12.2026 verifiziert (alter Index `gateway-logs-2026.12.05` inzwischen gelöscht, 06.12.2026). **Problem dokumentiert:** Fluent Bit ohne Offset-DB → vollständiger Re-Ingest bei jedem Neustart (~250 Mio. Duplikate, OOM); gefixt mit `DB` + Volume + `Ignore_Older 1h` + `trace_output Off` (06.12.2026).
- **Tracing:** verifiziert (05.12.2026): `[tracing]`-Block + `--profile tracing`; Jaeger zeigt `router` und `policy-engine`.
- Wichtig: Die Registrierung des Gateways in Cloud (outbound 443; EU: `api.eu.cloud.choreolabs.com/api-management/connect`) macht die API **sichtbar** (read-only), liefert aber **keine** Logs in die Cloud-Konsole – Logs bleiben im eigenen Stack. Das ist die Hybrid-Story, kein Cloud-Feature. **Stand 06.12.2026 (EU, getestet):** Das Gateway steht in der Konsole auf *Active* (Manifest mit 54 Policies gepusht), aber der Push der lokal angelegten RestApis schlug fehl – Fehler `a project is required as the gateway.api-platform.wso2.com/project-id metadata annotation`; der lokal angelegte Partner-Plan war dem Control Plane unbekannt (Subscription-Sync: 404). Die Konsolen-Sichtbarkeit der APIs ist damit **nicht verifiziert**.

### Beurteilung in einem Satz

Weg B ist kein „etwas mehr Arbeit“, sondern ein eigener Block – und er ist inzwischen **verifiziert**: Gateway + `ap` + UC1 + UC2 (JWT/Subscription/XML, 401 → 403 → 200, XML-Beat mit `request-rewrite` + `json-xml-mediator`) + OpenSearch-Logs stehen, inklusive API Portal 1.0.0 (Stand 05.12.2026). Er schliesst die Monitoring-Lücke ehrlich (eigene Pipeline, eigene Logs) und ist der Teil, der diesen Kunden beeindrucken dürfte, weil er self-hosted denkt. Für die Bühne einplanen: Docker und einmal pro Tag Trockenlauf.

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link> → *Sources*.
