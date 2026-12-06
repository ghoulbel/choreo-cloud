#!/bin/bash
set -e
cd ~/Documents/choreo-weg-b/uc2
[ -f transport-private.pem ] || openssl genrsa -out transport-private.pem 2048 >/dev/null 2>&1
[ -f transport-public.pem ] || openssl rsa -in transport-private.pem -pubout -out transport-public.pem >/dev/null 2>&1
python3 - <<'PY'
pub = open('transport-public.pem').read().rstrip()
indent = "                  "
api = (
"apiVersion: gateway.api-platform.wso2.com/v1\n"
"kind: RestApi\n"
"metadata:\n"
"  name: swiss-transport-api-v1.0\n"
"spec:\n"
"  displayName: Swiss-Transport-API\n"
"  version: v1.0\n"
"  context: /transports/$version\n"
"  upstream:\n"
"    main:\n"
"      url: https://transport.opendata.ch/v1\n"
"  policies:\n"
"    - name: jwt-auth\n"
"      version: v1\n"
"      params:\n"
"        issuers:\n"
"          - demo-issuer-001\n"
"      systemParameters:\n"
"        keyManagers:\n"
"          - name: DemoIssuer\n"
"            issuer: demo-issuer-001\n"
"            jwks:\n"
"              local:\n"
"                inline: |\n"
+ "\n".join(indent + l for l in pub.splitlines()) + "\n"
"    - name: subscription-validation\n"
"      version: v1\n"
"      params:\n"
"        subscriptionKeyHeader: Subscription-Key\n"
"  operations:\n"
"    - method: GET\n"
"      path: /connections\n"
"    - method: GET\n"
"      path: /stations\n"
)
open('uc2-api.yaml','w').write(api)
import secrets
tok = secrets.token_hex(32)
open('.sub-token','w').write(tok)
plan = (
"apiVersion: gateway.api-platform.wso2.com/v1\n"
"kind: SubscriptionPlan\n"
"metadata:\n"
"  name: partner-60-per-min\n"
"spec:\n"
"  planName: Partner\n"
"  status: ACTIVE\n"
"  stopOnQuotaReach: true\n"
"  throttleLimitCount: 60\n"
"  throttleLimitUnit: Min\n"
)
open('subscription-plan.yaml','w').write(plan)
sub = (
"apiVersion: gateway.api-platform.wso2.com/v1\n"
"kind: Subscription\n"
"metadata:\n"
"  name: demo-transport-partner\n"
"spec:\n"
"  externalRefId: demo-transport-sub-01\n"
"  apiId: swiss-transport-api-v1.0\n"
"  subscriptionPlanId: partner-60-per-min\n"
"  status: ACTIVE\n"
"  subscriptionToken: " + tok + "\n"
)
open('subscription.yaml','w').write(sub)
print('files written')
PY
chmod 600 .sub-token
export PATH=$HOME/Documents/choreo-weg-b/ap-extract/ap-linux-amd64-v0.9.3:$PATH
echo "=== apply api"
ap gateway apply --file uc2-api.yaml
echo "=== plan create"
ap gateway subscription-plan create --file subscription-plan.yaml
echo "=== subscription create"
ap gateway subscription create --file subscription.yaml
