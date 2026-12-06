<!-- confluence-id: 1435566081 -->
# 07 Weg A – Schritt für Schritt

Die Unterseite 02 erklärt *was* Weg A und Weg B sind. Diese Seite zeigt *wie* Weg A tatsächlich geht – so wie wir es für beide Use Cases in der integon-Umgebung gemacht haben. Wenn du die Schritte nachvollziehst, kannst du die APIs ohne Nachlesen aufsetzen.

Alle Schritte wurden in der **API Management Console** gemacht, nicht im regulären Cloud-Console-Bereich. Die URLs beginnen mit `/api-management/...`.

## Wo du dich bewegst

| Bereich | URL | Wofür |
|---|---|---|
| **API Management Console** | `https://console.eu.cloud.choreolabs.com/api-management/organizations/integon/projects/demo` | Alles, was die APIs betrifft: anlegen, Policies, Deploy, Publish |
| **Portal** | `https://ppn7gb59f4-portal-p01.dp1.eu.cloud.choreolabs.io/api-portal/integon/views/default` | Das, was der Konsument sieht: Schlüssel holen, abonnieren, testen |

- **Organisation:** integon
- **Projekt:** Demo
- **Gateways:** `Default` (im Demo-Tenant gibt es nur eins)
- **Kunden-Sichten:** Standard-View `default` im Portal

## Allgemeines Muster

1. **API anlegen** über die Konsole (REST-Client, Start with a contract, OpenAPI-Upload)
2. **Deploy** (immer über **Build and Deploy**, nie nur Deploy – Policy-Änderungen greifen erst danach)
3. **Policies** in Develop → Policies anwenden und erneut **Build and Deploy**
4. **Publish** ins Portal
5. **Im Portal abonnieren / Key generieren**
6. **End-to-end testen** und die Reihenfolge verstehen: 401 → 403 → 200 → 429

## Use Case 1 – St. Gallen Weather (einfach)

### 1. API anlegen

- Console → API Management → Projekt **Demo** → **Create API** → **REST API** → **Start with a contract**
- Upload: `demo/uc1-weather/openapi.yaml`
- **Endpoint** exakt: `https://api.open-meteo.com` — **kein Pfad, kein Query-String**
- Name: z. B. `st-gallen-weather`

**Wichtig:** Die Ressource im Vertrag muss der Upstream-Pfad sein (`/v1/forecast`), nicht ein eigener Proxy-Pfad. Ein eigener Proxy-Pfad (`/weather/current`) plus Request Rewrite (`ReplaceFullPath: /v1/forecast`) führte in der Praxis zu 404 – der Vertrag muss den Upstream spiegeln.

### 2. Deploy und erster Test

- **Deploy** → **Build and Deploy** (nicht nur Deploy)
- Test ohne Auth → erwartet **401** (noch keine Policy, dann 200? Nein: erst nach attach der API Key Auth – siehe Schritt 3)

### 3. API Key Auth anheften

- **Develop → Policies** → Filter oder Suche nach **API Key Auth** → auf **Global policies** ziehen → **Save changes**
- **Deploy** → **Build and Deploy**
- Test ohne Key → **401**
- Test mit Key → **200**

### 4. API Key generieren

- Im **Portal** → API **St. Gallen Weather** → **API Keys** → **Generate API key**
- Name z. B. `demo-uc1`, optional Ablaufdatum
- Key wird **nur einmal** angezeigt – sofort kopieren
- Aufruf:

```
curl -H "API-Key: <KEY>" \
  "https://t69ppcgxs4-gw-p1.dp1.eu.cloud.choreolabs.io/demo/st-gallen-weather/v1.0.0/v1/forecast?latitude=47.42&longitude=9.37&current=temperature_2m"
```

**Wichtig:** Dieser Aufruf-URL ist ein Beispiel aus einer konkreten Deployment — Subdomain-Präfix (`t69ppcgxs4-...`) und API-Name (`st-gallen-weather`) stammen aus der früheren Demo. Bei der Neuanlage den in der Konsole angezeigten Invoke-URL übernehmen, nicht den hier abtippen.

### 5. Basic Rate Limit

- **Develop → Policies** → **Basic Rate Limit** auf Global policies ziehen → z. B. **Requests: 3, Duration: 1 minute** → **Save changes** → **Build and Deploy**
- Vier schnelle Aufrufe: die ersten drei liefern **200**, der vierte **429**

### 6. Was du am Ende hast

- API mit **API Key Auth** (401 ohne Key)
- **Basic Rate Limit** (429 nach 3 Requests pro Minute)
- Beweiskette: 401 → 200 → 429


## Use Case 2 – Swiss Transport API (komplex)

### 1. Vertrag erstellen

- **demo/uc2-transport/openapi.yaml** – OpenAPI 3.x mit den Pfaden `/v1/connections`, `/v1/locations`, `/connections-xml`
- `/connections-xml` ist kein echter Upstream-Pfad; der JSON/XML-Mediator wandelt Format, nicht Protokoll – für den XML-Beat braucht es zusätzlich **Request Rewrite** (`/connections-xml` → `/v1/connections`) und **JSON/XML Mediator** auf **Command level** (siehe unten)

### 2. API anlegen und Deploy

- Console → Projekt **Demo** → **Create API** → **REST API** → **Start with a contract** → `demo/uc2-transport/openapi.yaml` → Endpoint `https://transport.opendata.ch`
- **Deploy** → **Build and Deploy**

### 3. JWT Auth (ThunderID)

- **Develop → Policies** → **JWT Auth** → Global policies → **Save changes** → **Build and Deploy**
- **ThunderID ist der Default-Key-Manager**; kein Setup nötig
- Im **Portal** → API → **Keys → OAuth2 Keys** → **Register OAuth2 client** (Key Manager **ThunderID**, Grant **client_credentials**)
- **Consumer Secret** wird nur einmal angezeigt – kopieren
- Auf dem Key-Eintrag **Get token** klicken → Consumer Secret eingeben → Token kopieren
- Aufruf mit `Authorization: Bearer <token>`:

```
curl -H "Authorization: Bearer <TOKEN>" \
  "https://ppn7gb59f4-portal-p01.dp1.eu.cloud.choreolabs.io/.../v1/connections?from=St.+Gallen&to=Zürich&limit=3"
```

- Ohne Token → **401**; mit Token → **200**

### 4. Subscription-Plan „Partner“ anlegen (org-level)

Die Pläne werden **nicht** im Portal, sondern **org-level** in der Konsole verwaltet:

- Console → API Management → **integon** → linke Spalte **Manage → Subscription Plans** → **Create plan**
- Plan: Name `Partner`, Limit **Request count: 60 / Minute**, Quota block aktiv → **Add plan**
- Plan ist org-level und gilt für alle APIs; er wird pro API beim **Publish** aktiviert

### 5. API ins Portal publizieren

- API → **Publish** → Portal/View wählen → **Partner**-Plan aktivieren → **Publish**

### 6. Im Portal abonnieren

- Portal → API **Swiss Transport API** → **Subscription plans** → **Subscribe**
- Nach dem Abonnieren erscheint **Subscription-Key**; kopieren

### 7. Subscription Validation anheften

- Console → Demo project → API → **Develop → Policies** → **Subscription Validation** → Global policies → **Save changes** → **Build and Deploy**

Testfolge:

| Credential | Ergebnis |
|---|---|
| kein Credential | **401** |
| nur Bearer Token | **403** |
| Bearer + Subscription-Key | **200** |
| >60 req/min | **429** (Advanced Rate Limit, sobald angeheftet) |

### 8. Erweiterte Policies (optional)

- **Advanced Rate Limit** auf Global policies → Partner-Grenzwerte (60/min)
- **Set Headers** als Demo-Beat

### 9. `/connections-xml` – Request Rewrite + JSON/XML Mediator

- **Resource Policies** für GET `/connections-xml`:
  - **Request Rewrite**: `/connections-xml` → `/v1/connections`
  - **JSON/XML Mediator**: `upstreamPayloadFormat: json`, `downsteamPayloadFormat: xml`
- **Save changes** → **Build and Deploy**
- Test:

```
curl -H "Authorization: Bearer <TOKEN>" -H "Subscription-Key: <KEY>" \
  "https://<invoke-url>/connections-xml?from=St.+Gallen&to=Zürich&limit=3"
```

Erwartet: **XML** statt JSON.

## Wichtige Lektionen aus UC1 und UC2

- **Save changes** ändert nur die Control Plane. Die Laufzeit zeigt den Zustand erst nach **Build and Deploy**.
- **Plain Deploy** übernimmt Policy-Änderungen **nicht**; auf diesem Tenant war der Request Rewrite nach einem einfachen Deploy noch nicht aktiv – erst **Build and Deploy** machte ihn wirksam.
- **API Keys** gibt es im Control Plane und im Portal; sie sind an die API gebunden, gelten für **alle API-Typen ausser GraphQL, MCP, SOAP und WebSub**.
- **Subscription-Key** ist ungleich API-Key und ungleich JWT; der Konsument signiert nie selbst ein JWT.
- **Subscription-Pläne** sind org-level; sie werden pro API beim Publish aktiviert.
- **Logs sind in diesem Tenant nicht zugesichert** – die reproduzierbaren Tests, Policies und der Status Active sind der Nachweis.
- **Trial-Tenant**: ein Environment, kein Rollback, keine Promotion. Bei unerwartetem Verhalten immer zuerst **Build and Deploy** prüfen.

## Backlog und offener Stand (Stand 05.12.2026)

Dieser Block ist absichtlich ehrlich: er trennt, was **belegt** ist, von dem, was **noch fehlt**. Weg A läuft nicht einfach vergessen aus – er bleibt in der Demo-Geschichte neben Weg B.

### Verifiziert (echte Läufe gegen den Trial-Tenant)

- UC1: Anlegen → Deploy → Publish → Portal; API-Key; Basic Rate Limit 3/min; ohne Key 401, mit Key 200, vierter Request 429.
- UC2: JWT via ThunderID (client_credentials): ohne Bearer 401, mit Bearer 200; Subscription Plan `Partner` (60 req/min, org-level) angelegt; Subscription Validation: ohne Key 401, Bearer ohne Subscription-Key 403, mit beidem 200.
- `/connections-xml`: Request Rewrite `/connections-xml` → `/v1/connections` + JSON/XML Mediator (`upstreamPayloadFormat: json`, `downsteamPayloadFormat: xml`) – Antwort ist XML.
- Portal `demo-portal` existiert; UC1/UC2-Tiles (`St. Gallen Weather02`, `Swiss Transport API`); Publish mit Plan-Aktivierung funktioniert.
- **Save changes ≠ Deploy**; Policy-Änderungen erst nach **Build and Deploy** wirksam (Request Rewrite war sonst nicht aktiv).

### Offen / nicht bewiesen (Backlog, kein Anspruch auf Vollständigkeit)

- **Kein Git-CI/CD in API Management Cloud.** Die aktuellen Cloud-Docs (choreolabs.com, geprüft 07.12.2026) kennen nur Proxys „from scratch“ oder „with a contract“ – keinen Repo-Connect und keinen Auto-Build aus Git. Git-basierte Pipelines gibt es nur über das eigene Gateway (Weg B, `ap` in CI) oder im separaten Developer-Platform-Produkt (eigener Trial). Das committed `demo/uc1-weather/.choreo/component.yaml` (8de44d0) bleibt ohne Konsolen-Gegenstück – bewusst belassen.
- **Trockenlauf**: keine durchgehende, getimete Probe des kompletten Ablaufs (90-Minuten-Fenster inkl. Fallbacks).
- **Stale Portal-Tile `St. Gallen Weather`** (alte UC1): per unterstütztem Weg nicht entfernbar; braucht Choreo-Support (oder Restore/Republish + Unpublish versuchen).
- **Advanced Rate Limit / Set Headers** als optionale Demo-Beats nicht geübt.
- **Self-hosted Gateway in Cloud registriert** (EU, `integon`): *Active* verifiziert am 06.12.2026; Manifest mit 54 Policies gepusht; Push der Weg-B-RestApis vom Control Plane abgelehnt (fehlende `gateway.api-platform.wso2.com/project-id`-Annotation); Read-only-Sichtbarkeit ungetestet.
- **Insights/Logs**: im MVP nicht vorhanden; Evidenz bleibt Repro-Requests – niemals Log-UI behaupten.

### Was es für den Abschluss braucht

1. Eine Trockenlauf-Session mit der Checkliste aus Unterseite 06.
2. Support-Ticket / Antwort zur stale Portal-Tile.

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe *Choreo Cloud - Demo → Sources*
