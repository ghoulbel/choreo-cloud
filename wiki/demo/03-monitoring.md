<!-- confluence-id: 1431568440 -->
# 03 Monitoring und Logging

Monitoring ist der Block, der eine Demo **abschliesst** statt sie zu beenden: nachdem Traffic erzeugt wurde, zeigt man, dass derselbe Traffic auch **erklärbar** ist. Wichtig: Es gibt **drei verschiedene Oberflächen**, und sie zeigen unterschiedliche Dinge.

## Die drei Oberflächen

| Oberfläche | Wo | Was man sieht | Aufbewahrung |
|---|---|---|---|
| **API Control Plane** | API-Konsole → *Observability → Logs* | Gateway-Logs: **Typ** (Gateway Access / Gateway Activity), **Environment**, **Level** (Debug/Error/Info/Warn) | Standard: **letzte 3 Tage** |
| **Choreo Cloud Console** | Konsole → *Observability → Logs / Alerts* | Runtime-Logs der Komponenten und die Alert-Historie | **3 Tage** (Komponenten-Logs) |
| **Eigenes Gateway (Weg B)** | deine Infrastruktur | volle Kontrolle: Logs nach OpenSearch/Elastic/Grafana Loki, Traces per **OpenTelemetry** nach Jaeger | deine Retention |

Für die Demo heisst das: **die ersten beiden reichen**, die dritte ist die Antwort auf „und wenn wir das länger brauchen?".

<ac:structured-macro ac:name="warning"><ac:rich-text-body><p><strong>Die 3-Tage-Falle.</strong> Wer nach der Demo ein Post-Mortem machen will, braucht einen Export oder Screenshots. Und: in manchen Tenants sind <strong>Metriken und Alert-Regeln per Feature-Flag abgeschaltet</strong> – vor der Demo prüfen, ob <em>Observability → Alerts</em> überhaupt sichtbar ist, statt es auf der Bühne zu entdecken.</p></ac:rich-text-body></ac:structured-macro>

## Was man zeigt

**1. Traffic erzeugen, dann suchen.** Erst ein paar Aufrufe gegen Use Case 1 und 2 (auch die fehlgeschlagenen!), dann *Observability → Logs* öffnen und nach `401`, `429` oder dem Pfad filtern. Der Punkt: **jeder abgewiesene Aufruf steht als Zeile da** – Governance ist nicht nur „blockiert", sondern „blockiert und begründet".

**2. Access vs. Activity.** Der Typ-Filter ist die Erklärung, die kein Konkurrent so direkt hat: *Access* = was der Client gesehen hat (Status, Latenz), *Activity* = was das Gateway getan hat. Umschalten und den gleichen Request in beiden Ansichten zeigen.

**3. Level-Filter.** Von *Info* auf *Error* wechseln – die Liste wird kürzer und relevanter. Das ist die Antwort auf „wie findet man im Betrieb das Problem?".

**4. Optional: Alert-Regel.** Eine Regel auf eine Komponente (z.B. „mehr als 10 Log-Zeilen mit ERROR") und einen Kanal (Webhook oder E-Mail) – dann *Send test alert*. Zwei Dinge dabei sagen, weil sie überraschen:
- Die **Regel gehört zur Komponente**, der **Kanal zur Umgebung**. Eine Regel läuft in jeder Umgebung, in die deployt wird – und schickt in jeder Umgebung an deren Kanäle. Genau das will man: Prod-On-Call, nicht Dev.
- E-Mail geht über **deinen eigenen SMTP-Server** (STARTTLS, Port 587 oder 2525), nicht über einen Plattform-Versand. Webhook-Ziele müssen **öffentlich erreichbar** sein.

## Was man vorbereitet

| Aufgabe | Detail |
|---|---|
| Traffic-Skript | 10–15 `curl`-Aufrufe inkl. 401 und 429, damit die Suche Treffer hat |
| Suchbegriffe festlegen | z.B. `401`, `429`, `/outages`, `XML` – vorher einmal probieren |
| Screenshot-Fallback | Log-Ansicht und Alert-Regel abfotografieren (3-Tage-Retention!) |
| Alert-Regel (optional) | Regel + Kanal anlegen, *Send test alert* einmal ausführen |
| Feature-Check | Sind *Metriken* und *Alerts* im Tenant sichtbar? |

## Was man **nicht** verspricht

- **Keine Langzeit-Analytik.** 3 Tage sind eine Betriebs-, keine Compliance-Retention. Wer Monate braucht, exportiert oder betreibt ein eigenes Gateway mit eigener Pipeline.
- **Keine Kosten-Dashboards.** Kostenlimits sind in der Konsole noch als *„Coming soon"* markiert.
- **Kein APM.** Es gibt Traces und Logs, aber kein verteiltes Tracing über beliebige Backends hinweg – dafür ist OpenTelemetry am eigenen Gateway der Weg.

## Der Satz für den Kunden

> „Wir sehen jeden Aufruf – auch die abgewiesenen – mit Status, Umgebung und Grund. Für die Demo reicht das; für den Betrieb entscheiden wir gemeinsam, ob drei Tage genug sind oder ob die Logs in Ihre eigene Pipeline gehen."

---

**Zurück:** <ac:link><ri:page ri:content-title="Choreo Cloud - Demo" /><ac:plain-text-link-body><![CDATA[Choreo Cloud - Demo]]></ac:plain-text-link-body></ac:link>

**Quellen:** siehe *Choreo Cloud - Demo → Sources*
