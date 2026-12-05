# Choreo Cloud Demo

OpenAPI descriptions for a hands-on demo of Choreo Cloud API Management.

## Use cases

Both APIs proxy real, keyless public data sources. No mock backend, no credentials.

- **Use case 1 (basic)** `demo/uc1-weather/openapi.yaml` — one endpoint, `GET /v1/forecast?latitude=&longitude=&current=`, backed by [Open-Meteo](https://open-meteo.com/) (endpoint `https://api.open-meteo.com`). Demonstrates: API-Key auth, rate limiting, publish to a portal.
- **Use case 2 (advanced)** `demo/uc2-transport/openapi.yaml` — three endpoints, `GET /connections`, `GET /locations`, `GET /connections-xml`, backed by [transport.opendata.ch](https://transport.opendata.ch/) (real Swiss timetable data). Demonstrates: OAuth2/JWT, rate limits, portal views, JSON to XML transformation.

## Weg B — self-hosted gateway

`weg-b/` contains a verified, credential-free copy of the self-hosted API
Platform gateway demo (gateway v1.2.0, `ap` CLI, RestApi + ApiKey CRs, Docker
and k3d Kubernetes paths, `test.sh` evidence storm). See `weg-b/README.md`.

## Validation

Both files lint clean with Redocly CLI (0 errors):

```
npx --yes @redocly/cli lint demo/uc1-weather/openapi.yaml demo/uc2-transport/openapi.yaml
```
