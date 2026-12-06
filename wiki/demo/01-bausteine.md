<!-- confluence-id: 1431633923 -->
# 01 Use Cases und Bausteine

## Bausteine im Detail

### Use Case 1 – einfach (Basis)

- **Zeigen:** Projekt → *Create API* → *Start with a contract* → OpenAPI-URL oder Upload → Kontext-URL → API-Key-Policy → *Build and deploy* → Test: ohne Key **401**, mit Key **200**.
- **Vorbereiten:** eine eigene OpenAPI-3.x-Datei (Swagger 2.x wird abgelehnt) mit **einem** GET auf `/v1/forecast?latitude=47.42&longitude=9.37&current=temperature_2m` (Endpoint = `https://api.open-meteo.com`), ein Projekt im Tenant. Ein eigener Proxy-Pfad mit **Request Rewrite** ist möglich – `/weather/current` + `ReplaceFullPath` → `/v1/forecast` funktioniert; Pfad und Upstream müssen nicht identisch sein. Kein Backend, kein Schlüssel, kein Hosting.
- **Falle:** „Save changes" ändert nur die Control Plane. Ohne **Build and Deploy** bleibt die API unverändert – und ein bestehender Build behält die alten Policies.

### Use Case 2 – komplex (Advanced)

Derselbe Datenraum, aber mit Governance-Tiefe: **drei Endpunkte, OAuth2 statt API-Key, mehrere Policies in einer Kette.**

| Punkt | Festlegung |
|---|---|
| Endpunkte | `GET /connections?from=&to=` und `GET /locations?query=` auf **transport.opendata.ch**, dazu `GET /connections-xml` (XML-Ausgabe) |
| Absicherung | **JWT Auth** → `Authorization: Bearer <token>` (ThunderID, Client-Credentials-Grant) |
| Zusätzlich | **Subscription-Plan** „Partner" + **Subscription Validation** → `Subscription-Key` |
| Policies (Reihenfolge) | Advanced Rate Limit → Subscription Validation → Set Headers → **JSON/XML Mediator** |
| Besonderheit | `/connections-xml` antwortet **XML**, die anderen JSON – ein Endpunkt, zwei Formate; das Quell-JSON ist tief verschachtelt (Stationen, Abfahrten, Gleise) |
| Portal | zweite **View** „public" mit eigenem URL, API dort veröffentlicht |

**Vorbereitung:**

- zweite OpenAPI-Datei mit den drei Operationen
- API anlegen (Weg A) oder YAML (Weg B)
- Policies anhängen und **Build and Deploy**
- Plan „Partner" (z. B. 60/min)
- OAuth2-Client im Portal registrieren, Token holen
- zweite View + Publish
- Testfälle vorbereiten

**Testfälle, die die Geschichte tragen:**
1. ohne Token → **401** (JWT Policy greift)
2. mit Token, ohne Subscription → **403/429** (Subscription Validation greift)
3. mit Token + Subscription → **200**
4. über dem Limit → **429** (Advanced Rate Limit)
5. `/connections-xml` → **XML**, nicht JSON (Mediator greift)
6. dieselbe API in der öffentlichen View sichtbar, in der internen nicht

**Was es beweist:** Policies sind eine *Kette* mit Reihenfolge, nicht eine Liste von Häkchen; zwei Credential-Arten koexistieren; Transformation ist ein Policy-Schritt; Views trennen Zielgruppen.

Live-Risiko einplanen – Screenshot-Fallback oder die **Dynamic Endpoint**-Policy, die den Upstream im Betrieb umbiegt.

### Advanced: Rate Limiting / Throttling

- **Zeigen:** Basic Rate Limit `requests: 3, duration: 1m` → vierter Aufruf **429**; danach Advanced Rate Limit (mehrdimensional) als Steigerung.
- **Vorbereiten:** Policy-Parameter **exakt** aus dem Policy Hub kopieren – sie sind pro Policy **und pro Version** unterschiedlich.
- **Falle:** Nicht mit Subscription-Plan-Limits verwechseln. Drei Mechanismen existieren: Basic, Advanced, Token-basiert (LLM) – plus Pläne.

### Advanced: Policies (Logging, Enrich)

- **Zeigen:** `Set Headers` (z. B. `X-API-Version: 1.0`) und `Log Message`; danach die Antwort im Test-Tab und im Gateway-Log.
- **Vorbereiten:** zwei Policies, die sichtbar und harmlos sind. Reihenfolge der Policies = Ausführungsreihenfolge (per Drag & Drop).
- **Falle:** „Enrich" heisst hier Header setzen oder Payload umschreiben – nicht anreichern aus einer Datenbank.

### SOAP-Backends anbinden

Viele Kunden haben SOAP-Backends. Choreo Cloud erzeugt **REST- und GraphQL-Proxies** – einen SOAP- oder WSDL-Proxy gibt es nicht, und deshalb baut das Gateway die Envelope auch nicht selbst. Diese Arbeit übernimmt ein Baustein daneben. Es gibt drei Kandidaten:

- **Interceptor Service** – eine mitgelieferte Policy aus dem Policy Hub, die **deinen eigenen kleinen Dienst** aufruft. Dieser Dienst hält das WSDL und baut die Envelope.
- **Custom Policy** – dieselbe Logik als eigener Go- oder Python-Code direkt im Gateway, aber nur auf einem Image, das du selbst baust.
- **Integrator** – ein Zusatzprodukt mit WSDL-Import und echtem SOAP-Client.

#### Drei Wege – ein Kriterium

Überall stellt sich dieselbe Frage: **wer baut die gültige SOAP-Envelope?**

| Weg | Was es ist | Wer baut die Envelope? | Cloud-Gateway? |
|---|---|---|---|
| **Interceptor Service** | Das Gateway ruft **deinen** HTTP-Dienst auf (request, response oder beides); der hält das WSDL als Client, baut die Envelope und übersetzt zurück | **dein Dienst** | **ja** |
| **Custom Policy** (Go/Python) | Dieselbe Envelope-Logik als Policy, eingebacken in ein Gateway-Image, das du selbst baust | **dein Code im Gateway** | nur eigenes Image |
| **Integrator / WSDL-Adapter** | WSDL-Import, echter SOAP-Client, REST-Fassade | **der Integrator** | eigenes Produkt |

Der **JSON/XML Mediator** steht bewusst nicht in dieser Liste: er wandelt Format, nicht Protokoll, und baut deshalb keine Envelope. Er hilft in zwei Situationen – wenn das Backend **nacktes XML** akzeptiert, und für die **Antwortseite** (JSON↔XML an den Client, das ist UC2 mit `/connections-xml`). Details weiter unten.

#### Wie du wählst

- **Echtes SOAP-Backend auf dem Cloud-Gateway**: **Interceptor Service**. Das ist der Standardfall und der einzige Weg ohne Zusatzprodukt und ohne eigenes Gateway.
- **Weg B läuft ohnehin, und dieselbe Logik soll für mehrere APIs gelten**: **Custom Policy**. Gleiche Arbeit, aber einmal ins Image gebaut und org-weit wiederverwendbar.
- **SOAP ist ein Bestand** – viele Services, WS-Security, MTOM, Fault-Mapping: **Integrator**. Dafür ist er gebaut.

- **Backend akzeptiert nur nacktes XML**, oder du brauchst nur die Richtung Backend → Client: **JSON/XML Mediator + Set Headers**. Kein SOAP-Weg, aber ohne Infrastruktur.

Kurz: Format wandeln ist die halbe Antwort – das Protokoll kennt der Interceptor, die Custom Policy oder der Integrator.

**Der Interceptor Service im Überblick:** ein kleiner Dienst (Ballerina, Go, Python, Node – das Gateway kennt nur „HTTP aufrufen"), der das WSDL als Client hält und XML↔JSON macht. Das Gateway behält Auth, Quota, Portal und Logs; der Dienst macht ausschliesslich die Protokollarbeit. Er liegt im **Request-Pfad**: jeder Aufruf zahlt den zusätzlichen Hop, und fällt der Dienst aus, fällt die API aus – also Produktionsinfrastruktur, kein Demo-Trick.

**Die Custom Policy im Überblick:** dieselbe Protokollarbeit, aber als Code, der **im Gateway selbst** läuft – geschrieben in **Go mit dem Policy-SDK** oder in **Python**, beschrieben durch eine `policy-definition.yaml`, die der Konsole sagt, welche Parameter es gibt. Mit `ap gateway image build` wird der Code in die beiden Gateway-Images eingebacken; nach dem **Sync** auf der Policies-Seite des Gateways hängt jede API der Organisation die Policy an wie eine mitgelieferte. Der Preis: sie läuft **nur auf Images, die du selbst gebaut hast** – Cloud-Gateway und Standard-Image lehnen den Deploy ab. Dafür kein zweiter Dienst im Request-Pfad, kein zusätzlicher Hop, keine 1-MiB-Grenze.

#### Der JSON/XML Mediator im Detail

Es gibt im ganzen Katalog **genau einen** Mediator – von 72 Policies im Open-Source-Repo, 41 in der Cloud-Edition. Er hat **zwei** Parameter, mehr nicht:

| Parameter | Werte | Bedeutung |
|---|---|---|
| `upstreamPayloadFormat` | `json` / `xml` | Format, das das **Backend** erwartet. Der Request wird dorthin konvertiert, die Response wird als dieses Format gelesen |
| `downsteamPayloadFormat` | `json` / `xml` | Format, das der **Client** spricht. Die Response wird dorthin zurückkonvertiert |

> **Der Tippfehler ist echt – im Schema und im Code:** der Schlüssel heisst wörtlich `downsteamPayloadFormat`, ohne „r".
> - Schema v1.1.0, [`policy-definition.yaml`](https://github.com/wso2/gateway-controllers/blob/main/policies/json-xml-mediator/policy-definition.yaml): `required: ["upstreamPayloadFormat", "downsteamPayloadFormat"]`
> - Implementierung, [`jsonxmlmediation.go:126`](https://github.com/wso2/gateway-controllers/blob/main/policies/json-xml-mediator/jsonxmlmediation.go#L126): `getPayloadFormat(params, "downsteamPayloadFormat", true)` – auch die Fehlermeldung im Code nennt den Schlüssel so
>
> Wer `downstreamPayloadFormat` schreibt, bekommt einen Validierungsfehler. Im Go-Code heisst das interne Feld richtig `downstreamPayloadFormat`; falsch geschrieben ist nur der Konfigurationsschlüssel.
>
> Quelle beider Stellen: [`wso2/gateway-controllers` → `policies/json-xml-mediator`](https://github.com/wso2/gateway-controllers/tree/main/policies/json-xml-mediator) (Open Source, Branch `main`)

Beide Werte müssen sich unterscheiden; `xml`+`xml` und `json`+`json` lehnt das Schema ab. Konvertiert wird **strukturell, nicht semantisch**:

```
{"meter":{"id":"M-17","value":21.4}}   ⇄   <meter><id>M-17</id><value>21.4</value></meter>
```

Damit ist sein Funktionsumfang vollständig beschrieben: zwei Formate, strukturelle Übersetzung. Was er nicht mitbringt – Envelope, Namespace, SOAP-Header, Feld-Mapping, Templates – übernimmt der Protokollschritt daneben: Interceptor Service oder Custom Policy.

#### Der Interceptor Service im Detail

Hier ist dokumentiert, was übergeben wird – aber im **Policy-Definition-File des Open-Source-Repos**, nicht in der Choreo-Doku.

| Parameter | Default | Bedeutung |
|---|---|---|
| `endpoint` | – (Pflicht) | Basis-URL, z. B. `https://adapter.example.ch/api/v1`. Die Policy ruft `{endpoint}/handle-request` und `{endpoint}/handle-response` |
| `request.includeRequestHeaders` | `true` | Request-Header mitgeben |
| `request.includeRequestBody` | `true` | Request-Body mitgeben |
| `request.passthroughOnError` | `false` | Bei Interceptor-Fehler durchlassen statt abbrechen |
| `response.includeRequestHeaders` | `false` | Request-Header auch in der Response-Phase |
| `response.includeRequestBody` | `false` | Request-Body auch in der Response-Phase |
| `response.includeResponseHeaders` | `true` | Response-Header mitgeben |
| `response.includeResponseBody` | `true` | Response-Body mitgeben |
| `timeoutMillis` | `5000` | erlaubt 100–60000 |
| `maxResponseSize` | `1048576` | Antwortgrösse des Interceptors in Bytes; darüber = Fehler |

**Was dein Dienst bekommt** (POST, JSON):

```json
{ "requestHeaders": { "...": "..." },
  "requestBody": "<body als String>",
  "invocationContext": {
    "requestId": "...", "apiName": "...", "apiVersion": "...",
    "vhost": "...", "method": "GET", "basePath": "/weather",
    "path": "/v1/forecast", "pathTemplate": "/v1/forecast",
    "scheme": "https" } }
```

In der Response-Phase kommen zusätzlich `responseCode`, `responseHeaders`, `responseBody` und `interceptorContext` – eine Map, die **du** in der Request-Phase setzt und in der Response-Phase wieder liest. Genau so wird aus einem REST-Aufruf ein SOAP-Call und zurück: die Request-Phase baut den Envelope und merkt sich im `interceptorContext`, was sie getan hat; die Response-Phase packt den SOAP-Body wieder aus.

**Was dein Dienst zurückgeben darf** – mehr als „Body tauschen":

| Feld | Wirkung |
|---|---|
| `body` | ersetzt den Body |
| `headersToAdd` / `headersToReplace` / `headersToRemove` | Header-Manipulation |
| `pathToRewrite` | eine andere Ressource ansprechen |
| `dynamicEndpoint` | auf einen **anderen benannten Upstream** routen |
| `directRespond` + `responseCode` | Request abbrechen und direkt antworten |
| `interceptorContext` | Zustand für die nächste Phase |

Dein Dienst bekommt Request und/oder Response und entscheidet selbst, was er damit tut; für SOAP baut er zusätzlich die Envelope. Ein Ballerina-Service mit WSDL-Client, der in der Request-Phase REST→SOAP und in der Response-Phase SOAP→XML macht, ist damit die **vollständige Brücke** – ohne Integrator, ohne zusätzliches Produkt, auf dem Cloud-Gateway.

Zu beachten: er liegt im Request-Pfad (Latenz, Ausfallrisiko), `maxResponseSize` begrenzt die Antwort, und TLS zwischen Gateway und Interceptor sollte echt sein – `tlsSkipVerify` ist nur für Entwicklung.

#### Die Custom Policy im Detail

Eine eigene Policy besteht aus **drei Teilen**:

| Teil | Inhalt |
|---|---|
| Policy-Code | `*.go` mit dem Gateway-Policy-SDK (dazu `go.mod` / `go.sum`) **oder** Python |
| `policy-definition.yaml` | Name, Version, Anzeigename, Beschreibung und die Parameter als JSON Schema |
| Eintrag in `build.yaml` | `name` und `filePath` der Policy – **ergänzt** die Liste der mitgelieferten Policies, ersetzt sie nicht |

**`policy-definition.yaml`** – daraus baut die Konsole das Konfigurationsformular:

| Feld | Was die Konsole daraus macht |
|---|---|
| `name` | identifiziert die Policy in der Organisation; lowercase kebab-case, max. 255 Zeichen |
| `version` | `vMAJOR.MINOR.PATCH`, max. 30 Zeichen – jede andere Form lehnt der Sync ab |
| `displayName` | Name im Bereich *Available policies*, max. 255 Zeichen |
| `description` | Text auf der Policies-Seite des Gateways und in *Available policies*, max. 1023 Zeichen |
| `parameters` | JSON Schema: die Konsole baut daraus das Formular, das Gateway validiert die Werte dagegen |

**Bauen.** Aus dem Gateway-Ordner heraus, also dort wo `build.yaml` liegt:

`ap gateway image build --name acme-gateway --repository registry.example.com/acme`

Ergebnis sind **zwei** Images – `…-gateway-controller` und `…-gateway-runtime`; mit `--push` gehen sie direkt in die Registry. Der Build schreibt zusätzlich `build-manifest.yaml` mit der exakten Version jeder Policy; das Controller-Image trägt eine Kopie davon, und daran erkennt das Gateway, welche seiner Policies eigene sind.

**Starten.** Docker Compose: die beiden Image-Zeilen in `docker-compose.override.yaml`, dann `docker compose up -d --force-recreate`. Kubernetes: `values.yaml` setzen und `helm upgrade … --reuse-values`. Prüfen mit `docker compose logs gateway-controller | grep "gateway manifest"` – dort muss *Successfully pushed gateway manifest to control plane* stehen.

**Sync.** API Gateways → Tab *Self-hosted* → Gateway → **Policies**: Name, Version, Beschreibung, Policy Type (*Policy Hub* oder *Custom*) und Sync-Status. Bei der eigenen Policy auf **Sync** – danach bestätigt die Konsole *Synced … to the organization*, und jede API der Organisation kann sie verwenden. Der Status heisst *Built-in* (mitgeliefert, kein Sync nötig), *Sync* (noch nicht in der Organisation, ggf. mit „Replaces vX.Y.Z") oder *Synced* (ggf. mit „Organization version: vX.Y.Z").

**Anhängen.** Develop → Policies. Eigene Policies haben **keine Kategorie** und sind deshalb unsichtbar, solange ein Kategoriefilter aktiv ist – im Bereich *Available policies* **All** wählen. Dann wie jede andere Policy ziehen, Parameter setzen, *Add*, *Save* und auf ein Gateway deployen, das die Policy enthält.

**Versionen.** Jede Änderung heisst: `version` erhöhen, Images neu bauen, Gateways neu starten. Ob zusätzlich ein Sync nötig ist, hängt am Teil der Version:

| Änderung | Beispiel | Sync? |
|---|---|---|
| Patch – Fehlerbehebung, gleiche Parameter | `v1.0.0` → `v1.0.1` | **nein** – die Organisation bleibt auf `v1.0.0`, die Gateways laufen `v1.0.1` |
| Minor – kompatible Erweiterung, z.B. ein optionaler Parameter | `v1.0.0` → `v1.1.0` | **ja** – ersetzt die Version in der Organisation, der neue Parameter wird sichtbar |
| Major – brechende Änderung | `v1.2.0` → `v2.0.0` | **ja** – beide Versionen existieren; bestehende APIs bleiben auf `v1`, bis `v2` angehängt wird |

APIs referenzieren eine Custom Policy über **Name und Major-Version**, und jedes Gateway, das eine solche API ausliefert, braucht genau diese Major-Version.

**Für SOAP heisst das:** die Policy bekommt den Request im Gateway und schreibt ihn um – Envelope bauen, `SOAPAction` und Namespace setzen, in der Response-Phase zurückübersetzen. Kein zweiter Dienst, kein Hop, keine Grössengrenze; dafür ein Go- oder Python-Codebestand und ein Rebuild-Zyklus: jede Änderung ist ein neues Image, ein Neustart und eine neue Version. Der Interceptor iteriert schneller (Code deployen, fertig), die Custom Policy läuft näher am Traffic und steht danach **allen** APIs der Organisation zur Verfügung.

**Wenn etwas klemmt.** *No gateway manifest found* – das Gateway hat seine Policies nicht gemeldet: Status *Active* prüfen und im Controller-Log nach `Failed to push gateway manifest` suchen. Policy fehlt auf der Policies-Seite – es laufen noch die Standard-Images (`docker compose images`) oder die Seite zeigt eine ältere Verbindung. Policy erscheint als *Policy Hub* statt *Custom* – das Controller-Image wurde nicht ersetzt oder `build-manifest.yaml` fehlt darin. Deploy zeigt *Failed* – das Ziel-Gateway hat die Policy oder diese Major-Version nicht; im Controller-Log steht `not found in loaded policy definitions`.

#### Was davon dokumentiert ist – und was nicht

| Aussage | Belegt? |
|---|---|
| JSON/XML Mediator „Converts payloads between JSON and XML formats" / „Mediates request and response payloads between downstream and upstream JSON/XML formats" | **ja** – Policy Hub / Policy-Katalog |
| Interceptor Service „Invokes a user-defined HTTP interceptor service in the request phase, the response phase, or both" | **ja** – Policy Hub / Policy-Katalog |
| Custom Policy: ein Gateway ohne die Policy **weist das Deployment ab** („This includes cloud gateways") | **ja** – wörtlich in den Cloud-Docs |
| Die **Parameter** dieser Policies (Feldnamen, Defaults, Timeout, Invocation-Context) | **ja – aber nicht auf choreolabs.com.** Der Cloud-Korpus hat pro Policy genau eine Zeile. Die vollständigen Schemata liegen im Open-Source-Repo: [`policies/json-xml-mediator`](https://github.com/wso2/gateway-controllers/tree/main/policies/json-xml-mediator) und [`policies/interceptor-service`](https://github.com/wso2/gateway-controllers/tree/main/policies/interceptor-service). Wer das zitiert, zitiert das Repo, nicht die Produktdoku |
| **Auth Gateway → Interceptor** | **nein, und es gibt sie im Schema nicht.** Die Policy kennt kein Feld für Credentials gegenüber dem Interceptor – nur `tlsSkipVerify`. Braucht der Adapter Auth, muss er sie aus den durchgereichten Headern ableiten (z. B. ein Gateway-Header, den nur das Gateway setzen kann) |

> „A gateway that doesn't have the policy refuses the deployment, and the deployment shows Failed. **This includes cloud gateways**, and self-hosted gateways that run the standard images. Deploy APIs that use a custom policy only to gateways that you built with it."
> – Cloud-Docs, *Custom policies*

#### Welche Policy auf welchem Gateway läuft

**Standard-Policies** (im Lieferumfang, aus dem Policy Hub) laufen auf jedem Gateway. **Custom Policies** nur dort, wo das Image sie enthält.

| Policy | Cloud-managed Gateway | Self-hosted, Standard-Image | Self-hosted, eigenes Image |
|---|---|---|---|
| **JSON/XML Mediator**, **Set Headers** *(Standard)* | ✅ | ✅ | ✅ |
| **Interceptor Service** *(Standard)* | ✅ | ✅ | ✅ |
| **Custom Policy** *(eigener Code)* | ❌ Deployment **Failed** | ❌ **Failed** | ✅ (Image mit `ap gateway image build` gebaut) |

Die verbreitete Kurzform „Custom Policies nur self-hosted" ist also **zu ungenau**: self-hosted mit Standard-Image reicht nicht – das Image muss die Policy enthalten. Und der Interceptor ist **kein** Self-hosted-Sonderweg, sondern eine ganz normale Policy, die auch auf dem Cloud-Gateway läuft.

#### Für die Demo

- **Zeigen:** den JSON/XML-Mediator auf der **Response**-Seite (UC2, `/connections-xml`) – eine Policy, ein sichtbarer Formatwechsel, funktioniert.
- **Erzählen:** die Leiter oben, mit dem Satz „für einen einzelnen SOAP-Fall brauchen Sie kein zusätzliches Produkt – ein kleiner Interceptor-Dienst genügt, Auth, Quota, Portal und Logs bleiben im Gateway."
- **Nicht live bauen:** REST→SOAP mit handgebautem Envelope. Ein Namespace-Fehler auf der Bühne killt die Geschichte, und der Kunde merkt zu Recht, dass es gebastelt war.

### Subscription / Portal

- **Zeigen:** Portal anlegen → Theme-ZIP hochladen → API publizieren → *Open Portal* → Konsument holt sich Key, optional Application und Subscription.
- **Vorbereiten:** Theme-ZIP (< 10 MB, Ordner `styles/ layout/ partials/ images/ pages/`, Variablen in `styles/main.css`), eine zweite *View* für „intern".
- **Falle:** Ein Portal ist **kein Projekt** und hat nichts zu bauen – es ist eine Sicht (Label-Filter) auf publizierte APIs. Und: **Applications sind optional**, eine Subscription braucht es nur bei einem Subscription-Rate-Limit.

#### Credentials – es sind drei, nicht eins

Das ist die Frage, die im Raum immer kommt („ist das ein JWT, das ich mit Client-Key und Secret selber signiere, oder ein Bearer-Token?"). Antwort: **weder noch pauschal – es hängt an den Policies der API.**

| Credential | Wann nötig | Woher | Header |
|---|---|---|---|
| **API Key** | Standardabsicherung. Kein Key Manager, **keine Application nötig**, gilt nur für diese eine API | API → **API Keys** → *Generate API key* (einmal sichtbar, danach nur gehasht gespeichert) | der Header aus der **API Key Auth**-Policy, Default **`API-Key`** |
| **Subscription Token** | **nur** wenn ein **Subscription-Rate-Limit** an der API hängt – sonst existiert er gar nicht | Portal → **Subscription plans** → *Subscribe*, später über *View subscription* | **`Subscription-Key`** |
| **OAuth2 Access Token** (ein JWT) | wenn die **JWT Auth**-Policy hängt und die API publiziert ist | Portal → **Keys → OAuth2 Keys → Register OAuth2 client**: Key Manager **ThunderID**, Grant **Client credentials** → Consumer Secret (nur einmal sichtbar) → **Get token** | **`Authorization: Bearer <token>`** |

- **Der Konsument signiert nie selbst ein JWT.** Er tauscht Client-ID und Secret beim Key Manager gegen ein Access Token – das *ist* ein JWT, aber ausgestellt von ThunderID, nicht vom Client.
- **Welche Credentials eine API verlangt**, steht in der API selbst: *Documentation → API Definition* → `securitySchemes` (`type: oauth2` = Access Token, `type: apiKey` nennt den Header in `name`) und `security`. Ein definiertes, aber nicht referenziertes Scheme ist **nicht** erforderlich. Ein Panel **Subscription plans** bedeutet: Subscription Token nötig.
- **API Keys gibt es für alle Typen ausser GraphQL, MCP, SOAP und WebSub.** Hängen mehrere Policies dran, müssen **alle** Credentials mitgeschickt werden (`Subscription-Key` *und* `API-Key`).
- **Vorbereiten:** API Key ist der schnelle Pfad (401 → 200). Subscription nur zeigen, wenn bewusst eine Subscription-Policy gesetzt wurde – sonst gibt es keinen Token zu zeigen. OAuth2/Client-Credentials lohnt sich nur, wenn „pro App eigene Credentials" erzählt werden soll; dann braucht es einen vorab registrierten Client.

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe *Choreo Cloud - Demo → Sources*
