#!/bin/sh
# Weg B UC1 evidence storm against a running self-hosted gateway.
# Usage:
#   UC1_API_KEY=<plaintext-key> ./test.sh [base-url]
# base-url defaults to the Docker ingress (https://localhost:8443).
# For k3d, pass https://localhost:8444.
BASE="${1:-https://localhost:8443}"
Q='latitude=47.42&longitude=9.37&current_weather=true'

echo "unauthenticated (expect 401):"
curl -sk -o /dev/null -w '%{http_code}\n' "$BASE/open-meteo/v1.0/forecast?$Q"

echo "keyed x4 (expect 200 200 200 429 within one minute):"
i=1
while [ "$i" -le 4 ]; do
  curl -sk -o /dev/null -w '%{http_code}\n' -H "API-Key: $UC1_API_KEY" "$BASE/open-meteo/v1.0/forecast?$Q"
  i=$((i + 1))
done
