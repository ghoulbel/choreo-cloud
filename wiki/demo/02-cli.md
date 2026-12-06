<!-- confluence-id: 1431404604 -->
# 02 Wege A und B

**Die zwei Wege liefern genau die zwei Use Cases aus Unterseite 01** – Weg A (Konsole) für Use Case 1 und 2, Weg B (eigenes Gateway mit `ap`) als zweiter Block für dieselben APIs.

## CLI richtig erzählen

Das ist der Punkt, an dem die meisten Demos falsch erzählen. Es gibt **drei Ebenen**, und nur zwei haben eine CLI:

| Ebene | CLI | Konsequenz für die Demo |
|---|---|---|
| **Choreo-Cloud-Control-Plane** (Konsolen-URL) | **Keine** – kein Personal Access Token, Service Accounts im EU-Tenant deaktiviert | API anlegen, promoten und publizieren ist **Konsolenarbeit** |
| **Gateway, das wir selbst betreiben** | **`ap`** gegen den Gateway Controller (`:9090`) | `ap gateway apply --file api.yaml` legt API **und** Policies an, xDS-Push, **kein Neustart**, Rollback = `git revert` |
| **Agent Control Plane** | **`amctl`**, inkl. `--client-id/--client-secret` | Build/Deploy/Rollback im CI möglich |

**Entscheidung, die wir vorher treffen müssen:** Zeigen wir Weg A (anlegen, deployen und publizieren per Klick in der Konsole) oder Weg B (`ap` gegen ein eigenes Gateway, dafür vollständig deklarativ)? Beides ist legitim – **Weg B** ist die stärkere Automatisierungsstory, **Weg A** die stärkere Plattformstory. **Nach der Verifikation vom 05.12.2026 ist Weg B der Lead, Weg A der Vergleich** (der Kunde interessiert sich mehr für self-hosted). Nicht beides in einem Durchgang.

Satz, der sitzen muss: *„Das Konsolen-UI ist die Control Plane, das Gateway ist die Laufzeit, und `ap` ist die Fernbedienung der Laufzeit."*

### Verifiziert am 05.12.2026 (Weg B, UC1)

Weg B wurde auf diesem Demo-Laptop mit Gateway `gateway/v1.2.0` tatsächlich aufgebaut und getestet – die Story ist keine Theorie:

- Gateway `gateway/v1.2.0` entpackt, `./scripts/setup.sh` (AES-256-Key, Listener-Zertifikat, Admin-Credentials), beide Container Up, `ap gateway health` → **Gateway healthy**.
- UC1 (Open-Meteo) als `RestApi` unter `/open-meteo/$version` angelegt, Policies `api-key-auth` (Header `API-Key`) und `basic-ratelimit` (3 Requests / 1 Minute), angewendet mit `ap gateway apply --file api.yaml` → deployed.
- Aufruf ohne Key → **401**; mit Key → **200**; vier schnelle Aufrufe → **200 200 200 429**.
- Logging aktiviert (`[controller/policy_engine.logging] format = "json"`, `[router.access_logs] format = "json"`), `docker compose --profile logging up -d` → **OpenSearch + Dashboards auf :5601**, Index `gateway-logs-<datum>`. Zugriffszeilen mit den echten `respCd` 401 / 200 / 429 wurden am 05.12.2026 verifiziert. **Problem dokumentiert (06.12.2026):** Fluent Bit hatte kein Offset-DB — jeder Neustart re-ingestierte den ganzen Docker-Log-Backlog (~250 Mio. Duplikat-Docs, OpenSearch wiederholt wegen OOM); Fix: `DB /fluent-bit/state/flb_tail.db` + Volume + `Ignore_Older 1h` + `trace_output Off`, Indizes einmal gelöscht, frischer Bestand.
- UC1 läuft gegen das echte `https://api.open-meteo.com/v1` (verifiziert: 200 mit echtem JSON).
- Tracing (OpenTelemetry → Jaeger) ist **verifiziert (05.12.2026)**: `[tracing]`-Block in `configs/config.toml` (Endpoint `otel-collector:4317`), `docker compose --profile tracing up -d`, eingehendes W3C `traceparent` wird übernommen. Jaeger zeigt Services `router` und `policy-engine`; Spans u. a. `policy.request.api-key-auth`, `policy.request.basic-ratelimit`, `policy.request.wso2_apip_sys_analytics`. Dashboards :5601 für Logs, :16686 für Jaeger.

**Einordnung:** Diese Logs gehören dem eigenen Stack – sie sind **kein** Cloud-Feature. Der korrekte Satz ist: *„Cloud-Konzept, eigene Infrastruktur: von aussen die Orchestrierung, nach innen die eigenen Daten.“*

### Was der CLI-Teil an Vorbereitung braucht

**Die harte Konsequenz: ohne eigenes Gateway gibt es keinen CLI-Teil.** `ap` spricht nicht mit Choreo Cloud, sondern mit einem Gateway Controller auf `:9090`. Wer die CLI zeigen will, muss dieses Gateway vorher aufsetzen – es ist Teil der Vorbereitung, nicht der Demo.

| Was | Details |
|---|---|
| **Rechner oder VM mit Docker** | Docker + Docker Compose. Der Demo-Laptop genügt; Internet nur für den Image-Pull nötig |
| **Gateway-Release entpacken** | `gateway/v1.2.0` → `wso2apip-api-gateway-1.2.0.zip`. `./scripts/setup.sh` erzeugt AES-256-Key für Daten at rest, Router-Zertifikat, `api-platform.env` und die Admin-Credentials |
| **Starten und prüfen** | `export ADMIN_USERNAME=admin; export ADMIN_PASSWORD='<einmalig angezeigt>'` → `docker compose up -d` → `curl http://localhost:9094/api/admin/v1/health` |
| **`ap` CLI verbinden** | `ap gateway add --display-name demo --server http://localhost:9090 --auth basic` → `ap gateway use --display-name demo` → `ap gateway health` |
| **API + Policies als YAML** | `ap gateway apply --file api.yaml` – API **und** Policies in einer Datei, `context: /pfad/$version`, `upstream.main.url`, `policies[]` |
| **Optional: in Cloud registrieren** | API Gateways → *Add API Gateway* → **Self-hosted** → Registration Token kopieren → Gateway startet mit Token, verbindet **outbound über WebSocket 443** (EU: `api.eu.cloud.choreolabs.com/api-management/connect` – getestet 06.12.2026, Gateway auf *Active*) |
| **Optional: CI-Anbindung** | GitHub Action mit `ap gateway apply` je Datei, Secrets für Server und Admin-Credentials, `git revert` als Rollback |


**Drei Fallen, die vorher geklärt sein müssen:**

1. **Ohne Registrierung zeigt die Cloud-Konsole nichts.** `ap gateway apply` deployt auf das lokale Gateway; Cloud kennt es nicht. Erst nach der Registrierung erscheint die API als *gateway-discovered* – sichtbar und beobachtbar, aber **read-only** und weiterhin über `ap` verwaltet. Das ist genau der Moment, in dem im Publikum jemand fragt „warum sehe ich das nicht in der Konsole?". **Stand 06.12.2026 (EU, verifiziert):** Die Registrierung selbst funktioniert – das Gateway steht in der Konsole auf *Active*, Manifest mit 54 Policies gepusht –, aber die lokal angelegten RestApis wurden vom Control Plane abgelehnt (Fehler `a project is required as the gateway.api-platform.wso2.com/project-id metadata annotation`), und der lokal angelegte Partner-Plan war dem Control Plane unbekannt (Subscription-Sync: 404). Die *gateway-discovered*-Sichtbarkeit und Read-only sind damit **nicht verifiziert**; Logs liefert die Cloud weiterhin nicht.
2. **Policy-`params` sind policy- und versionsabhängig.** Den `policies:`-Block vorher gegen die Policy-Hub-Seite der eingesetzten Gateway-Version prüfen und einmal trocken durchspielen.
3. **Egress-Firewall.** Die Registrierung braucht ausgehendes WebSocket auf 443. In einem restriktiven Firmennetz vorher testen – sonst bleibt das Gateway auf *Inactive*. (Der Test vom 06.12.2026 gegen den EU-Endpunkt `api.eu.cloud.choreolabs.com/api-management/connect` lief sauber durch.)

### Was die Konsole sieht – und was nicht

Sobald das Gateway **registriert und verbunden** ist, schiebt es jede API, die per `ap` entstanden ist, in die Control Plane. Das ist ein **Push, kein Poll**: über die bestehende ausgehende Verbindung, mit Backoff-Retries, und **bei jedem Reconnect werden alle Gateway-APIs erneut gepusht**. Was offline entstanden ist, erscheint also später. Der Sync ist standardmässig an (`deployment_sync_enabled = true`), und das Ergebnis steht pro API als *pending*, *success* oder *failed*. **Aber:** Der Push scheitert, wenn der API ein `gateway.api-platform.wso2.com/project-id`-Metadata fehlt – am 06.12.2026 genau so beobachtet (UC1- und UC2-RestApis abgelehnt; Manifest mit 54 Policies dagegen sauber gepusht).

| Was das Gateway besitzt | Was die Konsole zeigt |
|---|---|
| API angelegt über die Management-API des Gateways (`/api/management/v1/rest-apis`) | die API als **gateway-discovered**, im Projekt aus dem YAML |
| API **und** die angehängten Policies | in der API-Liste, Policies **read-only**, Banner „API is read-only and managed by the gateway" |
| Deploy, Stop, Redeploy | **read-only** – das bleibt am Gateway |
| – | **Test funktioniert wie bei jeder anderen API**: Gateway auswählen und aufrufen |

**Zwei Voraussetzungen, sonst erscheint nichts:**

1. **Das Projekt muss in der Konsole schon existieren.** Die YAML braucht die Annotation `gateway.api-platform.wso2.com/project-id` mit dem Handle dieses Projekts – ohne sie kommt nur *„A project is required for artifact kind"*.
2. **`metadata.name` muss eindeutig sein.** Eine Kollision ergibt *„artifact … already exists with kind …"*.

**Wenn es am Gateway läuft, aber in der Konsole fehlt:** Gateway nicht verbunden oder Push fehlgeschlagen. Prüfen, ob das Gateway *Active* ist, und im Controller-Log nach `DP->CP artifact push failed` suchen. Eine Änderung, die „nicht ankommt", ist meist nur die letzte **erfolgreich synchronisierte** Version.

**Satz fürs Publikum:** *„Diese API lebt als Code am Gateway. Die Konsole sieht sie, testet sie und zeigt ihre Policies – aber sie besitzt sie nicht."*

### Abnahmetests – damit am Demotag nichts kippt

Die drei Fallen sind keine Risiken, die man abwägt, sondern Bedingungen, die man **prüft**. Jede hat einen Test, der sie erledigt. Die Reihenfolge ist verbindlich: die Egress-Prüfung steht zuerst, weil eine Netzwerk-Ausnahme Vorlauf braucht; sie entscheidet auch, ob die Geschichte lokal oder mit Konsole erzählt wird.

| # | Prüfung | Wie | Bestanden wenn | Fällt durch wenn |
|---|---|---|---|---|
| 1 | **Falle 3 – Egress 443** | vom Gateway-Host aus: `openssl s_client -connect <control-plane-host>:443` bzw. `curl -sSI https://<control-plane-host>` | TLS-Handshake sauber, kein Proxy-Block | Firewall/Proxy – **Ausnahme beantragen, nicht improvisieren** |
| 2 | Gateway läuft | `docker compose up -d` → `curl http://localhost:9094/api/admin/v1/health` | HTTP **200** | Container down, Port belegt (`docker compose ps`, `logs`) |
| 3 | `ap` erreicht den Controller | `ap gateway add --display-name demo --server http://localhost:9090 --auth basic` → `ap gateway use` → `ap gateway health` | health grün | falsche URL oder Admin-Credentials |
| 4 | API per YAML | `ap gateway apply --file api.yaml` → `ap gateway api list` → Aufruf | API in der Liste, Antwort wie erwartet | `context`, `upstream.main.url` |
| 5 | **Falle 2 – Policies** | dieselbe Datei mit vollem `policies:`-Block, **jede** Policy einmal auslösen | Wirkung sichtbar: 429, gesetzter Header, XML-Antwort | `params` passen nicht zur Policy-Version |
| 6 | **Falle 1 – Registrierung** | API Gateways → *Add API Gateway* → **Self-hosted** → Token; Gateway mit Token starten | Gateway steht in der Konsole auf **Active** (06.12.2026, EU: verifiziert) | Logs: `DP->CP artifact push failed` – z.B. fehlende `project-id`-Annotation (am 06.12.2026 beobachtet) |
| 7 | **Falle 1b – Sichtbarkeit** | eine API anlegen, die es in der Konsole **noch nicht** gibt | erscheint als *gateway-discovered*, read-only, **Test läuft** – am 06.12.2026 **fehlgeschlagen**: Push abgelehnt (fehlende `project-id`-Annotation); Sichtbarkeit unverifiziert | `project-id`-Annotation fehlt, `metadata.name` doppelt |
| 8 | Reconnect-Sync | `docker compose restart`, dann die API am Gateway ändern | Änderung erscheint nach dem Reconnect in der Konsole | Sync-Flag, Verbindung |

**Wenn Test 1 scheitert,** ist Weg B nicht tot – aber die Cloud-Sichtbarkeit fällt weg. Dann ist die Story: lokales Gateway, `ap`, Test im Terminal; die Konsole zeigt nur Weg A. Diese Entscheidung fällt zu Beginn der Vorbereitung, nicht kurz vor der Demo: lieber ein ehrlicher, kleinerer CLI-Block als ein Gateway, das am Demotag auf *Inactive* steht.

**Zu Beginn der Demo-Vorphase werden Tests 2–5 und 8 mit der echten Demo-API und der echten YAML-Datei wiederholt.** Ein grüner Lauf mit einer Beispieldatei beweist nichts über die Datei, die auf der Bühne läuft.

**Fallback, wenn das Gateway am Demotag nicht läuft:** Weg A in der Konsole zeigen (API anlegen, Build and Deploy, Publish – alles per Klick) und den CLI-Teil als aufgezeichneten Screenshot oder als `ap gateway api list` gegen die lokale Instanz. Die Story bleibt dieselbe, der Beweis ist nur schwächer.

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link> → *Sources*.
