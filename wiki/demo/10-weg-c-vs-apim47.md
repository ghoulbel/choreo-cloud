<!-- confluence-id: 1436909572 -->
# 10 Weg C vs. APIM 4.7

Kurzeinordnung: **Weg C** (Self-hosted Gateway auf eigener Infra, Choreo-Cloud als Control Plane) und **WSO2 API Manager 4.7** sind **zwei verschiedene Produktlinien** desselben Herstellers, kein Upgrade-Pfad. Weg C ist die neue API-Platform-Schiene (Control Plane in der Cloud, Gateway bei dir, Git-YAML-first), APIM 4.7 ist die reife On-Premise-Linie (Komplett-Stack, Datenbank, Key Manager, Traffic Manager, Publisher und Developer Portal).

**Stand 2026-12-06 · integon-Trial-Tenant (endet 2026-12-31) · Weg C: API-Gateway v1.2 · Vergleich: APIM 4.7 (docs-apim, 4.7.0)**

## Kurzfazit

- Weg C gewinnt bei **Betrieb, Time-to-first-API, Grössenordnung, CLI/Git-Nativität und Kosten des Starts**.
- APIM 4.7 gewinnt bei **Funktionstiefe, Reife, Autonomie, Analytics, Monetarisierung und Observability**.
- Weg C tritt **nicht an, APIM zu ersetzen**. Die Demo-Botschaft bleibt: *«Weg C zeigt die Richtung (Cloud-CP + eigener Gateway), APIM 4.7 bleibt die Enterprise-Wahl on-prem.»*
- Ehrliche Einschränkung überall: Weg C ist **MVP**, APIM 4.7 ist **GA**.

## Was wir am 06.12.2026 in Weg C tatsächlich gebaut und verifiziert haben

| Beleg | Status |
|---|---|
| Self-hosted Gateway per Konsole angelegt, via WebSocket `connecting → connected` | belegt |
| Admin-Health `200`, Konsole zeigt Self-hosted **1 Active** (Cloud weiterhin 1 Active: Default) | belegt |
| RestApi-CR per curl in den Gateway angelegt (HTTP **201**, `state: deployed`) | belegt |
| Push an die Control Plane: `import-gateway-artifacts` → `success=1 failed=0` | belegt |
| API in der Konsole sichtbar als **gateway-discovered** (Project `Demo`), read-only | belegt |
| Aufruf über Gateway `https://localhost:18443/.../forecast` → **HTTP 200**, echte Open-Meteo-Daten | belegt |
| `basic-ratelimit` **5/min** → Burst erzeugt **429** | belegt (gateway-lokal, kein Cloud-Effekt) |
| `set-headers` greift (`x-hybrid-probe: gateway-discovered`) | belegt |
| **Custom Policy** `transform-payload-case` v1.0.0 gebaut, **im Konsolen-Tab Policies** sichtbar; Manifest `localCount=13 totalCount=55` | belegt |
| Policy-Bindung: gateway-discovered APIs per PUT/ap (Konsole read-only); **UI-erstellte APIs: Drag & Drop in Develop → Policies inkl. Custom-Palette (2026-12-06 verifiziert)** | belegt |
| **Entitlement/Subscription-Verhalten am Weg-C-Gateway** (z.B. Weg-A-artiges 403) | **ungetestet** |
| Observability-Profile (Jaeger/Grafana/Prometheus) im Hybrid-Stack | **ungetestet** (Profile nicht aktiv) |
| Verhalten des Data-Plane bei **wegfallender Control Plane** (201→verpflichtend?) | **ungetestet** (Konstruktion: letzter Stand) |
| GitOps (Commit → Pipeline → Gateway) | **fähig, nicht verdrahtet** |

## Gegenüberstellung

| Dimension | Weg C – Self-hosted GW + Choreo Cloud CP | APIM 4.7 – self-hosted / on-prem |
|---|---|---|
| **Hersteller/Linie** | API Platform (neue Schiene, API-Gateway v1.2) + Choreo-Cloud CP | API Manager 4.7, klassische Linie |
| **Betriebsautonomie** | Gateway läuft bei dir; CP ist SaaS → Abhängigkeit (Trial-Ende!) | 100 % on-prem, kein externer Dienst nötig |
| **Komponenten** | Controller + Runtime (Compose, ~2 Container) | Gateway + Key Manager + Traffic Manager + Publisher Portal + Developer Portal + Postgres/OpenSearch |
| **Grösse/Footprint** | Minimal (passt neben Weg B auf denselben Host) | Schwer (Kubernetes-Set oder VM-Set) |
| **Installation** | ZIP + `setup.sh` + Configure-Command + `docker compose up` | Helm `4.7.0-1` (`wso2am-*`-Charts) oder VM-Pattern |
| **Time-to-first-API** | Minuten (CR-PUT → 201 → bereit) | Stunden bis Tage (KM-Tenant, API-Import, Publish-Flow) |
| **API als Code / Git** | Native YAML-CRs (`ap gateway apply` / Management-REST), `git revert` als Rollback-Story | apictl + Projektstruktur; möglich, aber ceremoniel |
| **Lifecycle-Management** | Kein Draft→PUBLISHED-Flow für gateway-discovered APIs (Konsole read-only) | Vollständiger Lifecycle im Publisher (Prototype/PUBLISHED/…) |
| **Subscriptions / Entitlement** | Ungetestet am Weg-C-Gateway (Weg A zeigte 403; Weg B lokal ok) | Reif: KM-validierte Tokens, Subscription-Pläne |
| **Policy-Bindung** | Gateway-discovered: PUT/ap (read-only); UI-erstellte APIs: Develop → Policies (Drag & Drop, inkl. Custom-Policies) | Publisher-UI und apictl, umfangreichste Policy-Bibliothek |
| **Custom Policies** | Ja — filePath/gomodule in `build.yaml`, Image bauen (Builder-Falle: Go 1.26.5 vs. Module 1.26.10; 12 Hub-Module lokal vendoriert → erscheinen als *Custom*, nicht *Policy Hub*) | Ja — proprietär über Gateway-Image oder lokale Policy-JARs (Java) |
| **Analytics / Insights** | Nur über eigene Profile (Prometheus/Jaeger/Grafana), **ungetestet**; Konsole zeigt Active-Status + Policy-Katalog | Integrierte Traffic-Analytics/Dashboards (OpenSearch-basiert) |
| **Monetarisierung / Tiers** | Nein (MVP) | Ja (Subscription Plans, Monetization) |
| **Threat Protection** | Nur über eingebundene Hub-Policies; Entitlement ungetestet | Ja (JWT-Threat, Schema-Validierung, IP-Filter — 4.x) |
| **Developer Portal** | Choreo-Portal (leichtgewichtig, read-only-Publish, `demo-portal` heute leer) | Developer Portal (Subscriptions, Keys, Try-out, App-Management) |
| **GraphQL / WebSocket** | MVP: REST (WebSocket/GraphQL `Coming soon` in Konsole; Gateway-CRs typabhängig) | GraphQL GA-Klasse (ab 4.x), WebSocket-Support |
| **Observability** | Gateway-nativ (xDS Envoy), Observability-Compose-Profile ungetestet | Integriert + externe Alternative (Grafana/OpenSearch) |
| **HA / Skalierung** | Single Node (Demo); kein Cluster-Pattern, `localhost`-Registrierung | HA-fähig (K8s/distributed Patterns, Gate-Count bei Bedarf) |
| **CI/CD** | GitOps-fähig (fähig ≠ verdrahtet; Pipeline-Entwurf offen) | apictl + eigene Pipelines; dokumentiert |
| **Wissen/Doku/Schulung** | Jung, wenige Belege (Tech-Richtung; WSO2s strategische Schiene) | Umfangreich, Trainings, Blog-Base, Community, Support-Tail |
| **Lizenz-/Kostenbild** | SaaS-Lizenz/Trial-Abo (heute 25 Tage Trial) | On-prem: Installation + Infrastruktur + Support (Abo/perpetual) |
| **Datenhoheit** | DP in eigenem Netz, Metadaten (API-Symbole, Manifest) in CP | Vollständig on-prem; Daten verlassen das Unternehmen nicht |
| **Offline-/Air-gap-Betrieb** | Nein (CP zwingend für Deploys/Syncs) | Ja |
| **Support-Status** | MVP-Tenant; keine SLA-Zusicherung | GA, offizielle Support-Lifecycle |

## Wann nehme ich was?

**Weg C, wenn**
- ein kleines Team APIs schnell und skriptbar auf eigener Infra verfügbar machen will,
- Integration ohne Portal-/KM-Ballast ausreicht (interne APIs, Partner-Kommunikation mit eigenem Gateway),
- man die WSO2-Cloud-Control-Plane bewusst als **Management-Sicht** nutzen will und Datenhoheit im eigenen Netz behält,
- Kosten/Infra-Komfort wichtiger sind als Funktionsumfang.

**APIM 4.7, wenn**
- Entitlement, Monetarisierung, Threat Protection, Analytics und Developer Portal **aus einer Hand** gebraucht werden,
- Air-gap/On-prem ohne SaaS Pflicht ist (regulierte Branchen, kritische Infra),
- SLA, Support und GA-Status wichtiger sind als Time-to-first-API,
- der Betreiber einen echten Plattform-Betrieb mit Monitoring und Updates verantworten will.

**Kontext Demo-Framing** (ergänzt Weg A/B):

| | Weg A | Weg B | Weg C | APIM 4.7 |
|---|---|---|---|---|
| Governance-Komfort | hoch (UI) | gering | mittel | hoch |
| Automatisierung | gering | hoch | hoch | mittel |
| Selbst-Betrieb | nein | vollständig | Gateway ja, CP nein | vollständig |
| State heute | MVP, UC2-403-Defekt | production-nah | MVP, ungetestete Punkte | GA |

## Best of both worlds – ehrlich

Die kompakte Antwort auf «Hab ich mit Weg C das Beste aus beiden Welten?» — ja, mit expliziten Einschränkungen.

**Was Weg C in sich vereint**

- **UI-Sichtbarkeit**: Konsole → Gateways → Self-hosted → «ROG Hybrid Demo» zeigt Active/Connected-Status, Umgebung (`development`), den Policies-Katalog (54, davon Custom-Policy `transform-payload-case`) und den Deployment-Status der APIs — ohne die APIs in der Cloud zu hosten.
- **CLI-/GitOps-Ansatz**: deklarative RestApi-CRs, `ap gateway apply` oder Management-REST; sitzt in jeder Pipeline. Per-Commit-Trigger muss man selbst verdrahten — `git commit` triggert für gateway-discovered APIs nichts (`import-gateway-artifacts`-Re-Push bewiesen, `success=1`).
- **Custom Policies**: Builder-Flow verifiziert (`basic-ratelimit` enforced, `x-ratelimit-limit: 5`, Burst → `429`); `transform-payload-case` v1.0.0 in der Custom-Palette; UI-erstellte APIs können Custom Policies per Drag & Drop in Develop → Policies einbinden (2026-12-06 gesichtet, nicht angewendet).
- **Hybride Selbsthoheit**: Traffic läuft über Envoy on ROG; die Cloud ist Registry/Control Plane (ausgehende WebSocket-Verbindung) — kein Private Hosting der Daten, aber lokale Enforcement-Kontrolle.

**Was negativ ist / was Weg C nicht (oder noch nicht) hat**

- **Gateway-discovered APIs sind read-only in der Konsole** — Operationen materialisieren sich nicht («No available resources»), kein Policy-UI, kein Deploy-Button; Policies nur gateway-seitig (PUT/`ap`).
- **Custom Policies sind image-gebunden** — das Image lebt nur im Hybrid-Build; Cloud-Default ungetestet, Enforcement dort offen.
- **MVP-Grenzen**: keine Monetarisierung/Tiers, kein Threat Protection, kein voller Subscription-Flow-UI; `429` ist gateway-lokal — kein APIM-4.7-Ersatz, sondern die neue Schiene (API Platform v1.2).
- **Selbstbetrieb**: TLS, Restarts, Image-Pins nach Builder (Go ≥ 1.26.10; 12 Hub-Module mussten vendoriert werden → erscheinen als *Custom*).
- **Ungetestete Felder**: Entitlement/403 am Hybrid-Gateway, Verhalten bei Control-Plane-Ausfall, Observability-Profile ungetestet.
- **Trial endet 2026-12-31**; der beim manuellen Push verwendete PAT ist exponiert — Rotation offen.

## Grenzen und ehrliche Caveats (Weg C)

1. **Trial endet 2026-12-31** – danach CP-Verbindungen nicht erneuert; Gateway bedient weiter mit letztem Stand, aber ohne Syncs.
2. **Gateway-discovered APIs sind in der Konsole read-only** – Edit/Deploy/Promote laufen ausschliesslich über die Gateway-CLI/CRs.
3. **Policy-UI nur für UI-erstellte APIs** – gateway-discovered APIs binden per PUT/ap (Konsole read-only); der Gateway-Tab *Policies* ist ein reiner Katalog-View. Für UI-erstellte APIs zeigt Develop → Policies *Global* (z. B. JWT Auth, Subscription Validation) und *Resource policies* mit Drag & Drop aus der Palette (Policy Hub + Custom-Policies, `Transform Payload Case` v1.0.0 sichtbar, 2026-12-06 verifiziert, nicht angewendet). Wirksamkeit von Custom-Policies nur in Gateway-Images, die sie enthalten (ROG-Hybrid-Build) — auf dem Cloud-Default-Gateway ungetestet.
4. **Entitlement-validierung am Weg-C-Gateway nicht bewiesen** – Weg-A-Entitlement der Cloud ist ein separat bekannter Defekt (403); Weg B war lokal erfolgreich; Weg C wurde nicht mit Subscription-Keys getestet.
5. **`localhost:18443` registriert** – nur vom Demo-Host erreichbar; ein reales Deployment braucht eine echte Hostname/TLS-Resolution.
6. **Builder-Falle**: Policy-Module mit `go 1.26.10` scheitern am Go 1.26.5 des `gateway-builder:1.2.0`; Workaround: filePath-Vendoring (12 Hub-Module → erscheinen als *Custom*).
7. **Setup-output.log** enthält das Admin-Passwort im Klartext – nach Setup `shred`.
8. **Sicherheit**: Der integon-Trial ist ein geteilter SaaS-Tenant; keine echten Secrets in die Gateway-Konfiguration legen.

## Was APIM 4.7 konkret heute besser macht

- **Monetarisierung & Tiers**: Subscription-Pläne mit Rate-Limit-Matrix und optionaler Monetization – Weg C hat keinen derartigen Begriff.
- **Analytics & Traffic-Manager**: produktive Dashboards ohne Eigenbau; Weg C verlangt Grafana-Eigenbau (ungetestet).
- **Developer Portal**: end-to-end Subscriptions-Flow (Schlüssel erzeugen, Try-out, App-Management) – Weg C zeigt APIs read-only.
- **Threat Protection**: Request/Response-Validierung, JWT-Schutzprofile – Weg C: nur via eingebundene Hub-Policies (teils), Entitlement ungetestet.
- **Lifecycle & Promotion**: Dev→Test→Prod über APIs; Weg C kennt keinen Environments-Wechsel, `localhost`-only.
- **Ops-Ereignisliste**: KM, TM, Publisher, DevPortal melden Alarm – Weg C still (ausser Controller-Logs).
- **Souveränität ohne SaaS**: APIM läuft Air-gap; Weg C endet mit dem Trial.

## Was Weg C heute konkret besser macht

- **20 Minuten statt 2 Tage**: ZIP → verbunden → API deployed (heute live bewiesen).
- **Git-Commits ohne Release-Zyklen**: YAML ändern + `ap gateway apply` → binnen Sekunden live, CP ingests automatisch.
- **Zero Infrastruktur-Debt**: kein DB-Patchwork, kein KM-Betrieb, keine Portal-Installation.
- **Transparenz per Konstruktion**: DP-ausgehende WebSocket-Verbindung; kein offenes Server-Front-End am Gateway nötig; CP erfährt nur, was der APIP-Manifest sendet.
- **Kostengünstiger Einstieg**: Trial heute; eigene DP-Infra optional; APIM erfordert KM+Infra ≥ 3 VM-Klassen.

## Verweise

- [09 Weg C – Hybrid](09-weg-c-hybrid) – vollständiger Reproduktion-Guide mit verifizierten Belegen (v3, 2026-12-06)
- [08 Weg B – Schritt für Schritt](08-weg-b) – das gleiche Gateway ohne Cloud-CP (vollständig selbst betrieben)
- [07 Weg A – Schritt für Schritt](07-weg-a) – der zu Weg C gehörende fully-managed Cloud-Weg (MVP-Grenzen, UC2-403)
- [06 Setup, Checkliste, Grenzen](06-setup) – Abnahmetests und Grenzen
