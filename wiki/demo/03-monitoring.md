<!-- confluence-id: 1431568440 -->
# 03 Monitoring und Logging

Monitoring ist kein automatisch verfügbarer Block in diesem Demo-Tenant. In der aktuellen API-MVP-Konsole sind die dokumentierten Gateway-Logs **nicht** aufrufbar und **Insights** ist noch nicht aktiviert. Deshalb ist das Ziel nicht, vorab eine Log-Oberfläche zu zeigen, sondern **reproduzierbar zu beweisen, dass die API funktioniert und Requests regiert werden**.

## Was in diesem Tenant verifiziert ist

| Oberfläche / Status | Was tatsächlich zu sehen ist | Konsequenz fürs Demo |
|---|---|---|
| **Main Choreo Cloud Console** - `/organizations/integon/logs` | Runtime-Logs der Komponenten; diese Ansicht kann leer sein und ist **kein Nachweis für Gateway-Logs** | Nicht als Gateway-Monitoring vorführen |
| **API Management Console** - dokumentierte Route für `Observability` → `Logs` | Route ist im MVP nicht exponiert; die Konsole zeigt **„This route is not part of the API Platform MVP“** | Keine Filter, Access-vs-Activity oder Alert-Regel versprechen |
| **API Management Console** - `Insights` | Route existiert, zeigt aber **„Coming soon — We're building this feature right now“** | Keine Insights-Screenshots oder Metriken zeigen |
| **Eigenes Gateway (Weg B)** | Eigene Pipeline: Logs nach OpenSearch/Elastic/Loki, optional OpenTelemetry | **Verifiziert am 05.12.2026** – siehe nächster Abschnitt |

Es gibt in diesem Tenant **keinen belegbaren, live klickbaren Gateway-Log-Weißraum**. Nach der Live-Probe ist das eine Einschränkung, kein Konfigurationsfehler, den man auf der Bühne behebt.

## Verifiziert am 05.12.2026 – Weg B mit OpenSearch

Weg B ist die **einzige** Monitoring-Oberfläche der Demo, die wirklich funktioniert – weil sie dem eigenen Stack gehört:

- Gateway `gateway/v1.2.0` lokal aufgesetzt, `ap` CLI verbunden. UC1 (Open-Meteo) angewendet: `curl` ohne `API-Key` → **401**; mit Key → **200**; vier schnelle Aufrufe → **200 200 200 429**.
- In `configs/config.toml` `format = "json"` für `[router.access_logs]`, `[policy_engine.logging]`, `[controller.logging]` gesetzt, danach `docker compose --profile logging up -d`.
- **OpenSearch Dashboards :5601**, Index `gateway-logs-2026.12.05` (~70 000 Dokumente), Zugriffszeilen mit den echten `respCd`-Werten 401 / 200 / 429, Komponente `gateway-runtime`.
- Aussage fürs Publikum: *„Das sind eure Logs, in eurem OpenSearch – nicht die Cloud lügt sich über den Traffic, sie orchestriert ihn.“*

**Ehrliche Einordnung:** das ist ein Demo-Aufbau. Für Produktion: Retention, RBAC und Alerting in OpenSearch/Loki definieren. Tracing ist ebenfalls verifiziert (05.12.2026): Jaeger (:16686) zeigt `router` und `policy-engine` mit Spans pro Policy (`api-key-auth`, `basic-ratelimit`, `wso2_apip_sys_analytics`); eingehendes W3C `traceparent` wird übernommen. Weg A zeigt überprüfbare Requests (401/403/200/429) plus Status, weil die Cloud-Konsole in diesem MVP keine Gateway-Logs freigibt.

## Was wir stattdessen zeigen

Der Nachweis läuft über **reproduzierbare Requests und Konsolenstatus**:

1. **Unauthenticated → 401:** Aufruf ohne Credentials. UC1: ohne `API-Key`; UC2: ohne Bearer Token.
2. **Authorized → 200:** UC1 mit `API-Key`; UC2 mit `Authorization: Bearer …` und `Subscription-Key: …`.
3. **Subscription prüfen:** UC2 ohne `Subscription-Key` → 403; mit beidem → 200.
4. **Rate Limit prüfen:** UC1 mehrmals hintereinander; der vierte Aufruf → 429.
5. **Policies zeigen:** Develop → Policies: API Key Auth / Basic Rate Limit bzw. JWT Auth /Subscription Validation / XML-Mediator-Konfiguration.
6. **Deployment zeigen:** Deploy-Seite: Status **Active** bzw. letzte erfolgreiche Ausführung; nach Policy-Änderungen immer **Build and Deploy**.
7. **Portal zeigen:** Subscribe und View subscription bzw. API Listing.

Das reicht für die Demo: ** Governance ist nicht nur behauptet, sondern durch kontrollierte Requests und Konsolenstatus nachgewiesen.**

## Was man vorbereitet

- Ein kleines `curl`-Skript mit den drei erwarteten Antworten 401 / 200 / 429 für UC1und 401 / 403 / 200 für UC2.
- Die relevanten Konsolenansichten offen vorbereitet: *Overview* (Endpoint und Ressource), *Develop → Policies*, *Deploy*, *Test*, Portal.
- Screenshot- oder Command-Output-Fallback für Demotag: Requests sind reproduzierbar, auch wenn Internet/Upstream hakt.
- Falls Weg B gezeigt wird: separate Log-Pipeline mit eigener Persistenz vorbereiten; sie ist dann der ehrliche Ersatz für nicht verfügbare Cloud-Logs.

## Was wir nicht versprechen

- **Keine Gateway-Log-Suche** in diesem Tenant.
- **Keine Access-vs-Activity-Ansicht** in diesem Tenant.
- **Kein Level-Filter** und **keine Alert-Regel** über Gateway-Logs.
- **Keine Aussage über 3-Tage-Retention als live bekannten Zustand** – eine solche UI ist hier nicht freigeschaltet.
- **Kein APM oder verteiltes Tracing** in diesem Tenant.

## Der Satz für den Kunden

> „In diesem Tenant ist die Monitoring-Oberfläche noch nicht freigeschaltet – Insights ist als Coming soon markiert. Der Nachweis läuft deshalb über die reproduzierbaren Requests: 401 ohne Credential, 200 mit Credential, 429 beim Limit, dazu Status Active und die Policies in der Konsole. Sobald Sie den Insights-Bereich verfügbar machen, ergänzt dies denselben Ablauf.“

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe *Choreo Cloud - Demo → Sources*
