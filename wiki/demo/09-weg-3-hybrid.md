<!-- confluence-id: 1437007882 -->
# 09 Weg 3 – Hybrid

Weg 3 ist die Variante, die wir am 06.12.2026 aufgebaut haben: **Control Plane in der Choreo Cloud (Integon), Gateway self-hosted** auf dem Demo-Rechner. Weg A ist die vollständig verwaltete Konsolen-Variante, Weg B das vollständig selbst betriebene Gateway – hier bleiben die Firewall und die Runtime bei uns, während die Cloud die Steuerung übernimmt.

**Kurzfassung:** Der Connect des Gateways steht, eine CLI-erstellte API erscheint in der Konsole (gateway-discovered, read-only), Aufrufe über das Self-hosted-Gateway liefern echte Daten, `basic-ratelimit` erzwingt 429 – und eine **eigene Custom Policy** (`transform-payload-case`, v1.0.0) ist gebaut und in der Konsole im Tab *Policies* als **Custom** sichtbar.

## Architektur

| Baustein | Wo | Wofür |
|---|---|---|
| **Control Plane** (integon, EU) | `console.eu.cloud.choreolabs.com` | Projekte, APIs, Subscriptions, Policy-Sync – verwaltet |
| **Self-hosted Gateway** `ROG Hybrid Demo` | lokal, `wso2apip-api-gateway-1.2.0`, separater Compose-Stack | Runtime: Policies, Rate Limits, Enforcement |
| **`ap` CLI / Management-REST** | lokal | `ap gateway image build`, `POST /api/management/v1/rest-apis` |
| **API Portal** | nicht beteiligt | keine Veröffentlichung in diesem Pfad |

- Handle: `rog-hybrid-demo` · Type: `API Gateway` · Version: `API-Gateway v1.2` · Environment: `development` · URL: `https://localhost:18443`
- Verbindung: persistente WebSocket-Session zur Control Plane, Token nur einmal per Copy-Button (Quick Start) – der im Code-Block sichtbare Wert ist ein **Platzhalter**, kein echter Token
- Weg B bleibt vollständig unberührt (getrenntes Compose-Projekt, alle Host-Ports per `docker-compose.override.yaml` umgemappt)

## Was wir getan haben (2026-12-06)

1. **Gateway in der Konsole angelegt** – Manage → Gateways → Add API Gateway, Hosting *Self-hosted*, Environment `development`, URL `https://localhost:18443`. Status danach *Inactive*.
2. **Configure nach dem Quick Start** – Befehl per Copy-Button übernommen, **ohne den Token je als Plaintext zu benutzen**; Controller startete: `from=disconnected to=connected`, Admin-Health `200`. Konsole: **Self-hosted API gateways: 1 Active**.
3. **CLI-erstellte API wird sichtbar** – RestApi `hybrid-discovery-probe-v0.1` per Management-REST angelegt (`GET /forecast`, Upstream open-meteo, Annotation `gateway.api-platform.wso2.com/project-id: demo`). Controller: `API deployed successfully, pushing to control plane` → `import-gateway-artifacts … success=1 failed=0`. Die API erscheint in der Projektliste (*Hybrid Discovery Probe*), als gateway-discovered, Deployments read-only (`This API was created from a gateway … deploy, promote and stop actions are managed by the gateway`). Ohne die Annotation lehnt die Control Plane ab (`a project is required as the gateway.api-platform.wso2.com/project-id metadata annotation`).
4. **Aufruf über das Gateway** – `curl -sk https://localhost:18443/hybrid-probe/v0.1/forecast?latitude=47.42&longitude=9.37&current_weather=true` → **HTTP 200**, echte open-meteo-Daten; `x-hybrid-probe: gateway-discovered` (set-headers greift).
5. **Rate-Limit wirkt** – `basic-ratelimit` 5/min: Antworten tragen `x-ratelimit-limit: 5` / `remaining`; ab dem 6. Aufruf im Fenster → **HTTP 429**. Effect ist gateway-lokal (Weg-B-Art), **kein** Partner-Plan-/Entitlement-Verhalten der Cloud.
6. **Custom Policy gebaut und sichtbar** – Sample `transform-payload-case` als filePath-Policy in `build.yaml`, `ap gateway image build --name hybrid-demo-gateway` → **„Built gateway images with 55 policies“**; Stack mit den frischen Images neu gestartet, Controller meldet `Successfully pushed gateway manifest to control plane … policy_count=55`. Konsole → Tab *Policies* → Suche `transform-payload-case` → Eintrag **Custom** (v1.0.0) mit Sync-Button (Klick steht aus – Org-Freigabe).

## Ehrliche Grenzen und Erkenntnisse

- **MVP-Konsole, nicht GA.** Create-Flow kennt kein Policy-Feld; API-Detail hat keine Policy-Bindung; der *Policies*-Tab des Gateways ist ein reiner Katalog-View (installierte Policies, Name/Version/Type), kein Apply-Status pro API.
- **gateway-discovered APIs sind read-only** in der Konsole; ihre Definitionen werden von der Control Plane nicht materialisiert (UI zeigt *This API's definition does not expose any operations yet*).
- **Builder altert**: `gateway-builder:1.2.0` enthält Go 1.26.5; Policy-Module mit `go 1.26.10` schlagen fehl. Ausweg war das lokale Verwalten (Vendor-) der betroffenen Module; funktional identisch, sie erscheinen aber als **Custom** statt *Policy Hub*.
- **Optimistische UI**: Der Sync-Button bzw. die Policy-Verfügbarkeit im Picker reagiert, bevor ein expliziter Org-Sync bestätigt wurde - behandeln als Org-Mutation mit explizitem `go`, nicht als kosmetischer Schritt.
- **Token-Handling**: kein Rotate/Regenerate in der MVP-Konsole (nur Löschen + neu anlegen). Der Configure-Befehl mit echtem Token existierte zeitweise im Klartext auf dem Demo-Rechner (`setup-output.log`) – nach der Demo löschen/chmod.
- Weg B vollständig unberührt; getrennte Volumes, getrenntes Netzwerk, `--force-recreate` nur auf dem Hybrid-Stack.

## Offen

- Sync-Klick der Custom Policy in der Konsole (explizites Agency-`go` nötig; danach ist sie org-weit verfügbar)
- Löschen der Probe-API `hybrid-discovery-probe-v0.1` (Gateway + Konsole)
- Weg-B-Admin-Passwort: ist in einem Arbeitstranskript exponiert – Rotation offen
- Weg-A-UC2-403 (Plattform-Defekt; nur über WSO2/Choreo-Support lösbar)
- **Trial endet 2026-12-31**
