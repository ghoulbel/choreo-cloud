<!-- confluence-id: 1431306294 -->
# Choreo Cloud - Demo

<ac:structured-macro ac:name="info"><ac:rich-text-body><p><strong>Vorbereitungsplan, nicht Drehbuch.</strong> Dieses Dokument beantwortet eine einzige Frage: <em>Was müssen wir können, bauen und bereitstellen, damit die Demo steht?</em> Die Details liegen in neun Unterseiten – hier steht nur, was wir zeigen, was noch entschieden werden muss und in welchem Schritt was kommt.</p></ac:rich-text-body></ac:structured-macro>

## Ziel und Scope

| | Inhalt |
|---|---|
| **Im Zentrum** | **API Management** – API anlegen, absichern, deployen, testen, publizieren, konsumieren |
| **Monitoring, ehrlich** | **Keine Gateway-Logs im MVP** – Self-test mit curl, Active-Status, Policies; Insights ist „Coming soon“ (Unterseite 03) |
| **Lead nach Verifikation 05.12.2026** | **Weg B – selbst betriebenes Gateway mit `ap` CLI** (Kunde interessiert sich mehr für self-hosted); Weg A über die Cloud-Konsole bleibt der Vergleichs-Block |
| **Optionaler Ausbau** | **SOAP-Backend anbinden** – Interceptor Service auf dem Cloud-Gateway; Custom Policy nur auf einem eigenen Gateway-Image (Unterseite 04) |
| **Option, Zukunftssicherung** | **AI Gateway** – Teil von **Agent Management**, nicht von API Management |
| **Optionales Feature** | **Agent Runtime / Agent Management** |

Der AI-Teil ist bewusst optional: wenig Vorbereitung, macht die Geschichte zukunftsfähig, darf aber die API-Management-Story nie überlagern. Fällt Zeit weg, fällt zuerst der Agent, dann der AI-Block.

## Die zwei Use Cases

Die Demo steigert sich: **erst einfach, dann anspruchsvoll.** Beide APIs lesen **echte, öffentliche Daten** – Open-Meteo und transport.opendata.ch – beschrieben durch **zwei** eigene OpenAPI-Dateien. Kein Mock-Backend, kein Schlüssel beim Datenlieferanten.

| | **Use Case 1 – einfach (Basis)** | **Use Case 2 – komplex (Advanced)** |
|---|---|---|
| **Wofür** | Ein Partner fragt Wetter-/Messwerte für St. Gallen ab – der klassische, abzusichernde Zugriff | Dieselbe Idee mit echtem Governance-Anspruch: mehrere Endpunkte, zwei Credential-Arten, verknüpfte Policies |
| **Endpunkte** | **einer:** `GET /v1/forecast?latitude=&longitude=&current=` → Open-Meteo (Endpoint = `https://api.open-meteo.com`, Ressource = Pfad `/v1/forecast`) | **mehrere:** `GET /connections?from=&to=`, `GET /locations?query=` → transport.opendata.ch, dazu `GET /connections-xml` als XML-Variante |
| **Absicherung** | **API Key** (`API-Key`) – ein Header, fertig | **OAuth2 / JWT** (`Authorization: Bearer`) über ThunderID, plus Subscription-Plan |
| **Policies** | Basic Rate Limit (3/min) + `Set Headers` | **Kette:** Advanced Rate Limit (mehrdimensional) → Subscription Validation → `Set Headers` → **JSON/XML Mediator** (REST rein, XML raus) |
| **Portal-View** | **intern** (Label-Filter) | **öffentlich** (zweite View, eigener URL) |
| **Was es beweist** | Absichern (401 → 200), Limit (429), Deploy und Publish bis ins Portal | Policy-Reihenfolge, zwei Credential-Arten, Transformation, Views, AI-Hub (`llms.txt`, `apis.md`) |

Beide Quellen sind **offen und schlüssellos**. Sie bringen echte Schweizer Daten ins Bild und machen die Transformation an einem realistisch verschachtelten Payload vorführbar. Der Nachteil: die Demo hängt am Internet und an einem fremden Dienst. Dafür gibt es zwei Vorkehrungen. Erstens ein Screenshot-Fallback, falls am Demotag gar nichts antwortet. Zweitens die **Dynamic Endpoint**-Policy: sie schickt die Aufrufe zur Laufzeit auf einen anderen, vorher definierten Upstream, statt auf den ausgefallenen. Details: Unterseite 01.

**Wichtig für UC1:** Endpoint im Portal/Konsole ist nur `https://api.open-meteo.com` (kein Pfad, kein Query-String). Ein eigener Proxy-Pfad wie `/weather/current` plus **Request Rewrite** (`ReplaceFullPath: /v1/forecast`) funktioniert – der Vertrag muss den Upstream-Pfad nicht spiegeln. Und: Nach dem Anfügen von Policies (Rate Limit, Set Headers, API Key Auth) immer **Build and Deploy**, nicht nur `Save`.

## Die zwei Wege – beide werden gezeigt

| | **Weg A – über die Konsole** | **Weg B – über ein eigenes Gateway** |
|---|---|---|
| Was wir tun | API in der Konsole anlegen (OpenAPI importieren) | Gateway lokal starten, API als YAML mit `ap gateway apply` aus Git ausliefern |
| Was automatisch läuft | nichts – Build and Deploy und Publish sind Klicks | alles, was im Repo steht – inklusive Policies |
| Was es zeigt | Plattform: Lifecycle, Portal, Governance | Automatisierung: API als Code, Rollback per `git revert` |

In der Demo ist **Weg B der Lead** (self-hosted, `ap` CLI, OpenSearch-Logs – genau das, was den Kunden interessiert; UC1 ist darauf verifiziert), **Weg A der Vergleichs-Block** (UC1 und UC2 entstehen in der Cloud-Konsole sichtbar; UC2 bleibt dort). Die Botschaft: selbst betreiben heisst nicht auf Governance verzichten – und die Cloud-Konsole zeigt denselben Gateway-Runtime, nur ohne die eigenen Daten bei Ihnen. Details: Unterseiten 02 und 03.

## Die acht Bausteine

| Baustein | Was der Kunde sieht |
|---|---|
| **Use Cases + API Management** | Zwei APIs entstehen, werden abgesichert, deployt, getestet, publiziert |
| **Monitoring, verifiziert** | Weg B: eigene OpenSearch-Logs (401/200/429 echt nachweisbar) · Weg A: reproduzierbare 401/403/200/429 + Active-Deployment + Policies (Cloud-MVP hat keine Gateway-Logs) |
| **Weg A (Konsole)** | In der Konsole anlegen, absichern, Build and Deploy, Publish – alles per Klick |
| **SOAP via Interceptor** *(optional)* | Ein SOAP-Backend hinter einer REST-API, ohne Zusatzprodukt |
| **Custom Policy** *(optional)* | Eigenes Gateway-Image mit eigener Policy – Weg B / Weg C |
| **Weg B (eigenes Gateway + CLI)** | Dieselbe API als YAML im Repo, per `ap` ausgeliefert, kein Neustart |
| **AI Gateway** *(optional)* | Ein Modellaufruf mit Token-Limit und Guardrail |
| **Agent** *(optional)* | Ein Agent mit eigener Identität und Trace |

## Unterseiten

- <ac:link><ri:page ri:content-title="01 Use Cases und Bausteine" /><ac:plain-text-link-body><![CDATA[01 · Use Cases und Bausteine]]></ac:plain-text-link-body></ac:link> – die beiden APIs im Detail, Policies, Subscription, Portal und die drei Credentials
- <ac:link><ri:page ri:content-title="02 Wege A und B" /><ac:plain-text-link-body><![CDATA[02 · Wege A und B]]></ac:plain-text-link-body></ac:link> – der Konsolen-Pfad und der CLI-Pfad mit eigenem Gateway
- <ac:link><ri:page ri:content-title="03 Monitoring und Logging" /><ac:plain-text-link-body><![CDATA[03 · Monitoring und Logging]]></ac:plain-text-link-body></ac:link> – kein Log-UI im MVP, relevanter Nachweis via Requests und Policies
- <ac:link><ri:page ri:content-title="04 SOAP-Backend anbinden" /><ac:plain-text-link-body><![CDATA[04 · SOAP-Backend anbinden]]></ac:plain-text-link-body></ac:link> – Interceptor Service auf dem Cloud-Gateway, Custom Policy nur auf eigenem Image
- <ac:link><ri:page ri:content-title="05 AI Gateway als Option" /><ac:plain-text-link-body><![CDATA[05 · AI Gateway als Option]]></ac:plain-text-link-body></ac:link> – wo er sitzt, was er kann, was wir nicht versprechen
- <ac:link><ri:page ri:content-title="06 Setup, Checkliste, Grenzen" /><ac:plain-text-link-body><![CDATA[06 · Setup, Checkliste, Grenzen]]></ac:plain-text-link-body></ac:link> – Abnahmetests, Checkliste (in Reihenfolge) und die Grenzen
- <ac:link><ri:page ri:content-title="07 Weg A – Schritt für Schritt" /><ac:plain-text-link-body><![CDATA[07 · Weg A – Schritt für Schritt]]></ac:plain-text-link-body></ac:link> – konkrete Klickpfade für UC1 und UC2, so wie wir sie gebaut haben
- <ac:link><ri:page ri:content-title="08 Weg B – Schritt für Schritt" /><ac:plain-text-link-body><![CDATA[08 · Weg B – Schritt für Schritt]]></ac:plain-text-link-body></ac:link> – lokales Gateway mit `ap` CLI, UC1/UC2 verifiziert, OpenSearch/Jaeger, API Portal
- <ac:link><ri:page ri:content-title="09 Weg C – Hybrid" /><ac:plain-text-link-body><![CDATA[09 · Weg C – Hybrid]]></ac:plain-text-link-body></ac:link> – Cloud Control Plane + self-hosted Gateway (2026-12-06): gateway-discovered APIs, Custom Policy, 429-Nachweis
- <ac:link><ri:page ri:content-title="10 Weg C vs. APIM 4.7" /><ac:plain-text-link-body><![CDATA[10 · Weg C vs. APIM 4.7]]></ac:plain-text-link-body></ac:link> – Cloud Control Plane vs. APIM 4.7: Gegenüberstellung, Entscheidungsmatrix, Caveats (2026-12-06)

## Festgelegt und offen

**AI-Auftritt: Aufzeichnung.** Provider im Tenant registriert, ein Aufruf mit Token-Limit, ein zweiter ohne, 60 Sekunden Video, im Präsens erzählt. Das beweist, dass es läuft, und kostet am Demotag kein Risiko. Aufgenommen wird aus dem **eigenen** Tenant, deshalb prüft die Checkliste als ersten Schritt, ob Agent Management dort aktiv ist. Live nur, wenn der Kunde ausdrücklich für AI oder Agents kommt; darüber entscheidet der letzte Test vor der Demo.

**Offen:** Agent – nur wenn die Aufzeichnung steht und danach noch Zeit bleibt.

## Grenzen auf einen Blick

- **Ein Environment** – der Trial-Tenant kennt keine Promotion. Es gibt keinen Weg Dev → Test → Prod; was deployt ist, ist deployt.
- **Kein Rollback für API-Proxies** – ein fehlerhafter Deploy wird durch einen neuen Deploy korrigiert, nicht zurückgerollt. Bei Weg B ist `git revert` der Ersatz.
- **Kein Design-Modus im Portal** – das Aussehen kommt aus einem Theme-ZIP, nicht aus einem Live-Editor.
- **Custom Policies nur auf einem selbst gebauten Gateway-Image** – Cloud-Gateway und Standard-Image lehnen den Deploy ab (*Failed*).
- **Keine CLI für die Cloud-Control-Plane** – `ap` spricht mit einem eigenen Gateway-Controller, nicht mit der Konsole.
- **Keine Gateway-Logs/Insights im MVP** – Nachweis über aktive Deployments, Policies und reproduzierbare Requests.

Die vollständige Tabelle mit allen Punkten steht in Unterseite 06.

## Sources

- [API Management – Cloud](https://choreolabs.com/documentation/api-management/cloud/)
- [Create an API proxy](https://choreolabs.com/documentation/api-management/cloud/api-control-plane/create-api-proxy/overview/)
- [Attach and manage policies](https://choreolabs.com/documentation/api-management/cloud/api-control-plane/develop-api-proxy/policy/attach-and-manage-policies/)
- [Policy Hub](https://choreolabs.com/documentation/api-management/cloud/policy-hub/overview/)
- [Deploy an API proxy](https://choreolabs.com/documentation/api-management/cloud/api-control-plane/deploy-api-proxy/overview/)
- [Publish an API](https://choreolabs.com/documentation/api-management/cloud/api-control-plane/publish-api-proxy/publish-an-api/)
- [AI Agent Management – Cloud](https://choreolabs.com/documentation/ai-agent-management/cloud/)
- [AI Gateway concepts](https://choreolabs.com/documentation/ai-agent-management/cloud/concepts/llm-service-provider/)
- [`ap` CLI reference](https://choreolabs.com/documentation/api-management/self-hosted/tools/cli/reference/)
- [Standalone gateway quick start](https://choreolabs.com/documentation/api-management/api-gateway/latest/quick-start-guide/)
