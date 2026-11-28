#!/usr/bin/env bash
set -eu
bash scripts/validate.sh
curl -fsS --retry 30 --retry-delay 2 --retry-connrefused http://localhost:3100/ready
headers=$(mktemp); trap 'rm -f "$headers"' EXIT
status=$(curl -sS -D "$headers" -o /dev/null -w '%{http_code}' http://localhost:8080/api/eligibility/demo/exception)
[ "$status" = 500 ]
id=$(awk 'tolower($1)=="x-correlation-id:" {gsub(/\r/,"",$2); print $2; exit}' "$headers")
[ -n "$id" ]
for i in $(seq 1 30); do
 result=$(curl -fsSG http://localhost:3100/loki/api/v1/query_range --data-urlencode "query={service=\"eligibility-service\"} |= \"$id\" |= \"POC_DEMO_EXCEPTION\"")
 if printf '%s' "$result" | grep -q 'IllegalStateException' && printf '%s' "$result" | grep -q 'DemoExceptionController'; then echo "PASS: centralized exception and stack trace, correlationId=$id"; exit 0; fi
 sleep 2
done
echo 'FAIL: exception not found in Loki' >&2; exit 1
