<!-- confluence-id: 1431732233 -->
# 04 SOAP-Backend anbinden

<ac:structured-macro ac:name="info"><ac:rich-text-body><p><strong>Warum diese Seite.</strong> Viele Kunden haben SOAP-Backends, und Choreo Cloud erzeugt ausschliesslich REST- und GraphQL-Proxies: kein SOAP/WSDL-Proxy, kein WSDL-Import. Ein <em>fertiges</em> SOAP-Produkt gibt es also nicht. <strong>Es gibt aber Bausteine, die es lösen</strong> – eine mitgelieferte Policy plus ein Stück eigener Code, dieselbe Logik als eigene Policy auf einem eigenen Gateway-Image, oder der Integrator. Die Frage ist deshalb nicht „welche Policy?", sondern „<em>wer baut das Envelope?</em>". Diese Seite beschreibt die Wege, was sie kosten und was wir davon zeigen.</p></ac:rich-text-body></ac:structured-macro>

## Die Ausgangslage

Ein REST-Aufruf mit JSON muss zu einem SOAP-Aufruf werden. Das ist **kein Formatproblem**, sondern ein **Protokollproblem**: Das Ziel erwartet ein `<soapenv:Envelope>` mit `<soapenv:Body>`, einem Operations-Element und dem richtigen Namespace – und es dispatcht auf genau dieses Operations-Element.

**Drei Ebenen, die man auseinanderhalten muss.**

- **Produkt:** ein SOAP- oder WSDL-Proxy existiert nicht, und niemand baut die Envelope für uns.
- **Mitgelieferter Baustein:** der **Interceptor Service** ist eine Policy aus dem Policy Hub. Sie ist da, sie läuft auf dem Cloud-Gateway, und sie braucht dahinter nur unseren Dienst.
- **Eigener Code im Gateway:** die **Custom Policy** ist derselbe Gedanke als Go- oder Python-Code – aber nur auf einem Image, das wir selbst bauen.

Dazwischen liegt der **Integrator** als Zusatzprodukt.

| Was | Kann das Envelope bauen? | Rolle |
|---|---|---|
| **Interceptor Service** | **ja** | Ein Dienst, den wir schreiben. Er hält den WSDL-Client und macht die Protokollarbeit |
| **Custom Policy** | **ja** | Dieselbe Logik als Go/Python-Policy – aber **nur** auf einem Gateway-Image, das wir selbst bauen |
| **Integrator / WSDL-Adapter** | **ja** | Zusatzprodukt. Richtig, wenn SOAP ein Bestand ist, nicht ein Fall |

Details zum Mediator und zum Interceptor-Vertrag: Unterseite 01, Abschnitt „SOAP-Backends anbinden".

## Weg 1 – Interceptor Service (Cloud-Gateway, Weg A)

**Die Idee:** Das Gateway ruft in der Request- und/oder Response-Phase **unseren** HTTP-Dienst auf, gibt ihm Body, Header und Invocation-Context und übernimmt, was zurückkommt. Unser Dienst hält den WSDL-Client – also entsteht Envelope, Namespace, `SOAPAction` und Fault-Handling dort, wo Programmcode hingehört, nicht in einer Policy.

```
Client ── JSON ──▶ Gateway (Auth · Quota · Portal · Logs)
                     └─▶ POST {endpoint}/handle-request    { requestBody, requestHeaders, invocationContext }
                              ◀── { body: "<soapenv:Envelope>…", headersToAdd: { SOAPAction: "…" } }
                     └─▶ SOAP-Backend  ◀── Response oder Fault
                     └─▶ POST {endpoint}/handle-response   { responseBody, responseHeaders, interceptorContext }
                              ◀── { body: "{\"meter\":{\"value\":21.4}}" }
Client ◀── JSON
```

**Vorbereiten**

| Schritt | Detail |
|---|---|
| SOAP-Backend | eigenes, minimales Backend **mit WSDL** (z. B. ein Messwert-Endpunkt). Öffentliche Testdienste sind für eine Kunden-Demo zu unzuverlässig |
| Interceptor-Dienst | Ballerina (WSDL-Client, XML↔JSON) oder Go/Python/Node. Zwei Routen: `/handle-request`, `/handle-response` |
| Erreichbarkeit | HTTPS-Endpunkt, vom Gateway aus erreichbar (öffentlich oder private network) |
| Policy anhängen | API → Develop → Policies → *Interceptor Service* → `endpoint` setzen, Request- und Response-Block aktivieren → **Save changes** → **Build and Deploy** |
| Testfälle | siehe unten |

**Die wichtigsten Parameter** (vollständig auf Unterseite 01): `endpoint`, `request.includeRequestHeaders` / `includeRequestBody`, `response.includeResponseHeaders` / `includeResponseBody`, `passthroughOnError`, `timeoutMillis` (Default 5000), `maxResponseSize` (1 MiB).

**Testfälle, die die Geschichte tragen**

1. JSON rein → JSON raus, Backend hat ein valides Envelope gesehen (**200**)
2. Backend antwortet mit SOAP-Fault → der Client bekommt ein **sauberes JSON-Fehlerobjekt**, keinen rohen Envelope
3. Backend nicht erreichbar → definiertes Verhalten (`passthroughOnError`), kein hängender Request
4. Antwort grösser als **1 MiB** → der Interceptor schlägt fehl (Grenze kennen, bevor sie zuschlägt)
5. Latenz: der zusätzliche Hop ist messbar – im Log sichtbar machen, nicht verstecken

**Fallen**

- Der Interceptor liegt **im Request-Pfad**: fällt er aus, fällt die API aus. Das ist Produktionsinfrastruktur, kein Demo-Trick.
- Die Policy kennt **kein Credential** für den Aufruf des Interceptors (nur `tlsSkipVerify` für Entwicklung). Wenn der Dienst Auth braucht: über einen Header, den nur das Gateway setzen kann.
- `maxResponseSize` ist eine harte Grenze – grosse SOAP-Antworten werden zum Fehlerfall.

**Was es beweist:** REST-Governance vor einem SOAP-Backend, **ohne Zusatzprodukt**, auf dem Cloud-Gateway – Auth, Quota, Portal und Logs bleiben, wo sie hingehören.

## Weg 2 – Custom Policy (nur eigenes Gateway, Weg B)

**Die Idee:** Statt eines separaten Dienstes wandert die Logik als Policy ins Gateway-Image. Damit das funktioniert, muss die Policy **im Image** sein:

> „A gateway that doesn't have the policy refuses the deployment, and the deployment shows Failed. **This includes cloud gateways**, and self-hosted gateways that run the standard images. Deploy APIs that use a custom policy only to gateways that you built with it."
>
> – Choreo Cloud Dokumentation, *Custom policies*

| Ziel-Gateway | Custom Policy |
|---|---|
| Cloud-managed (`Default`) | ❌ Deployment schlägt fehl |
| Self-hosted, Standard-Image | ❌ Deployment schlägt fehl |
| Self-hosted, Image mit der Policy gebaut (`ap gateway image build`) | ✅ funktioniert |

**Vorbereiten**

| Schritt | Detail |
|---|---|
| Policy schreiben | Go oder Python + `policy-definition.yaml` (Parameter, Verhalten) |
| Image bauen | `ap gateway image build` mit der Policy, Image verteilen |
| Gateway starten | Wie Weg B (Unterseite 02), Image mit der Policy |
| Deployen und testen | `ap gateway apply` bzw. Deployment auf dieses Gateway, Testfälle wie oben |

**Wann sinnvoll:** wenn Weg B ohnehin läuft **und** die Logik wiederverwendbar sein soll (mehrere APIs, gleiche Transformation). Für **einen** Fall ist es die teuerste der drei Varianten.

**Was es beweist:** Die Plattform ist bis in den Gateway-Code erweiterbar – dieselbe Runtime, eigenes Image, volle Kontrolle.

## Was wir für die Demo empfehlen

| Entscheidung | Empfehlung | Begründung |
|---|---|---|
| **Interceptor** | **zeigen**, wenn ein echtes SOAP-Backend bereitsteht | auf dem Cloud-Gateway sichtbar, kein Zusatzprodukt |
| **Custom Policy** | **erzählen** (Folie), nicht bauen – ausser Weg B wird ohnehin gebaut | für einen Einzelfall der teuerste Weg |
| **Integrator** | **nennen**, nicht zeigen | richtige Antwort für SOAP-Bestände, falsche für einen Fall |
| **SOAP-Backend** | eigenes, minimales Backend mit WSDL | stabil am Demotag, WSDL gehört uns, keine fremde Verfügbarkeit |

**Wenn kein SOAP-Backend bereitsteht:** den Block **erklären, nicht vortäuschen**. Ein handgebautes Envelope im Mediator faultet auf der Bühne – und genau das ist der Moment, in dem die Geschichte kippt.


## Grenzen

- **Kein WSDL-Import**, kein SOAP-Proxy, keine SOAP-Policy in Cloud API Management.
- **Kein SOAP-Fault-Mapping** out of the box – Faults müssen im Interceptor übersetzt werden.
- **Custom Policy nur auf eigenem Image** – Cloud- und Standard-Gateways lehnen das Deployment ab.
- **Interceptor = Produktionsinfrastruktur**: eigener Dienst, eigene Überwachung, eigener Ausfall.
- **Integrator bleibt der Weg für SOAP-Bestände** – WS-Security, MTOM, mehrere Namespaces und Schema-Validierung sind dort zu Hause, nicht in einer Policy.

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe *Choreo Cloud - Demo → Sources*
