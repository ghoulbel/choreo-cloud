<!-- confluence-id: 1431470154 -->
# 06 Setup, Checkliste, Grenzen

## Setup-Checkliste

Die Reihenfolge ist verbindlich: eine Person macht alles, jeder Verzug verschiebt alles danach.

| # | Was |
|---|---|
| 1 | Tenant prüfen (Trial: **1 Environment**, Gateway `Default`, **5 APIs**), Zugänge, Entscheidung Weg A oder B · **Agent Management aktiv?** (ohne das gibt es kein AI-Gateway, egal was wir später entscheiden) |
| 2 | Zwei OpenAPI-Dateien (3.x, mit `operationId`s und Beispielantworten): UC1 `/weather/current` → `api.open-meteo.com`, UC2 `/connections`, `/stations`, `/connections-xml` → `transport.opendata.ch`. **Kein Backend, kein Hosting** |
| 3 | Repo mit `openapi.yaml` (+ `.choreo/component.yaml`, falls Weg A) |
| 4 | API angelegt, API-Key erzeugt, **Build and Deploy** erfolgreich, 401/200 verifiziert |
| 5 | Rate Limit + Set Headers eingebaut und getestet (429 gesehen) |
| 6 | Portal + Theme-ZIP, zweite View, Publikation · **AI-Entscheid**: Agent Management im Tenant aktiv? Provider-Key getestet? → live oder Ausblick |
| 7 | Nur falls AI live: LLM-Provider + Guardrail + Token-Limit, ein Aufruf Ende-zu-Ende |
| 8 | Trockenlauf Ende-zu-Ende, Screenshots aller kritischen Zustände |
| 9 | Zweites Browserfenster: Portal · Logs · Test-Tab vorbereitet |

## Grenzen, die wir vorher kennen

| Grenze | Konsequenz |
|---|---|
| **1 Environment** im Trial | Keine Promotion vorführbar – nicht anmoderieren |
| **Kein Rollback** für API-Proxies | Nur neu deployen oder vorwärts promoten; Agent-Rollback gibt es, API-Rollback nicht |
| **Kein Design-Modus** im Portal | Theming ausschliesslich per ZIP |
| **Keine Monetarisierung** | Subscription-Pläne haben **kein Preisfeld** |
| **Keine CLI** für die Cloud-Control-Plane | Nicht „CLI-getrieben" sagen, während die Konsole gezeigt wird |
| **Custom Policies** nur auf einem selbst gebauten Gateway-Image | Cloud-Gateway und Standard-Image lehnen den Deploy ab (*Failed*) |
| **Logs 3 Tage** | Post-Mortem nur mit Export/Screenshots |

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link> → *Sources*.
