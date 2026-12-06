# Weg B — self-hosted API Platform gateway

Same open-source gateway distribution that Choreo Cloud registers as a
"self-hosted gateway" (outbound WebSocket on 443, read-only APIs in the
console). Here it runs **standalone**, without any Choreo account.

Verified 2026-12-05: gateway v1.2.0, real Open-Meteo backend,
unauthenticated → `401`, keyed → `200` (real JSON), 4th call within one
minute → `429` (3/min basic-ratelimit). Verified on Docker and on a local
k3d Kubernetes cluster.

## Layout

```
uc1/api.yaml            RestApi CR: api-key-auth + basic-ratelimit (3/min)
uc1/api-key.yaml        ApiKey CR (first key printed once — store it safely)
uc1/test.sh             401 / 200 / 429 evidence storm
k8s/gateway-k8s.yaml    Kubernetes manifest (see below)
uc2/                    UC2 artifacts (see below)
```

## UC2 – advanced (verified 2026-12-05/06)

Artifacts in `uc2/` (this directory, credential-free):

- `uc2-api.yaml` – RestApi CR (einzige kanonische Datei): `jwt-auth` via DemoIssuer keyManager, `/connections` + `/locations` + `/connections-xml`; die XML-Route trägt auf Resource-Ebene `request-rewrite` → `/connections` + `json-xml-mediator`
- `uc2-setup.sh` – keygen + `ap gateway apply`
- `uc2-jwt.py` – RS256 demo JWT via openssl
- `subscription-plan.yaml` – `Partner`, 60/Min, `stopOnQuotaReach: true`

Verification (2026-12-06, ROG gateway, real backend `transport.opendata.ch`):

- no token → **401**; RS256 JWT → **200**
- 60× 200, then **HTTP 429** at Partner 60/min
- Verified on the self-hosted gateway incl. 429 – no Cloud involvement.

**NOT in this repo by design** (secrets/local state): `.sub-token`, `.jwt`,
`uc2-api` Subscription manifest with embedded token (`subscription.yaml`),
`transport-private.pem` / `transport-public.pem`, `uc2-api.yaml.bak-*`.
The local demo dir is `~/Documents/choreo-weg-b/uc2/` on the demo machine.

Gateway-registered RestApis (externalRefId, plan UUID, JWKS/config.toml
keymanager) are machine-local; see Confluence page 08 for step-by-step.

**No credentials in this repo.** Gateway admin password, AES-256 key and the
already-created API key stay machine-local (`.admin.env`, `.api-key.env`,
both gitignored or outside the repo).

## Docker (fastest)

```sh
# latest release: https://github.com/wso2/api-platform/releases (gateway/*)
curl -fsSLO https://github.com/wso2/api-platform/releases/download/gateway/v1.2.0/wso2apip-api-gateway-1.2.0.zip
unzip wso2apip-api-gateway-1.2.0.zip && cd wso2apip-api-gateway-1.2.0
GATEWAY_AES256_KEY=<base64-32-bytes> ./scripts/setup.sh   # prints admin creds once
docker compose up -d
```

Register and deploy UC1 (ap CLI v0.9.x):

```sh
ap gateway add --display-name demo --server http://localhost:9090 \
  --admin-server http://localhost:9094 --auth basic --no-interactive \
  --username admin --password "$GATEWAY_ADMIN_PASSWORD"
ap gateway use --display-name demo
ap gateway apply --file uc1/api.yaml
ap gateway rest-api api-key create --file uc1/api-key.yaml   # key printed ONCE
UC1_API_KEY=<plaintext> uc1/test.sh                          # 401 / 200 200 200 429
```

Optional observability profiles (JSON logs required in `configs/config.toml`):

```sh
docker compose --profile logging up -d   # Fluent Bit → OpenSearch :9200, Dashboards :5601
docker compose --profile tracing up -d   # OpenTelemetry collector → Jaeger :16686
```

## Kubernetes (k3d smoke path)

`k8s/gateway-k8s.yaml` is the exact manifest verified on k3s-in-k3d. It
references pre-created secrets (`gw-env`, `gw-certs`, `gw-keys`,
`llm-pricing`) and the `gateway-config` ConfigMap, which the Docker
`scripts/setup.sh` generates under the hood — on a cluster, create them
from the same sources (`configs/config.toml`, `configs/llm-pricing/`,
listener cert, AES-256 key) first. Two Kubernetes-specific details that
cost time if missed:

- Kubernetes `command:` **overrides** the image ENTRYPOINT; the compose
  `command:` lines become `args:`.
- The controller Service must expose **xDS ports 18000 and 18001**
  (router, policy engine), not the compose-level 8081.

Test through the LoadBalancer: `https://localhost:8444/open-meteo/v1.0/forecast?latitude=47.42&longitude=9.37&current_weather=true`

## Notes

- Public ingress: HTTP 8080, HTTPS 8443 (self-signed listener cert, use `-k`).
- Path = context + operation: `/open-meteo/v1.0/forecast`. `$version` in the
  context expands from `spec.version`.
- The Cloud "self-hosted gateway" registration uses the same distribution
  plus `GATEWAY_CONTROLPLANE_HOST=connect.bijira.dev` and a
  `GATEWAY_REGISTRATION_TOKEN` (outbound WebSocket, port 443).
- W3C `traceparent` / `tracestate` propagate automatically;
  pass `-H "traceparent: 00-<trace-id>-<span-id>-01"` to join a trace.
