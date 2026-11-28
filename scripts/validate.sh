#!/usr/bin/env bash
set -eu
for port in 8080 8081 8082; do curl -fsS --retry 30 --retry-delay 2 --retry-connrefused "http://localhost:$port/actuator/health"; echo; done
curl -fsS http://localhost:8080/api/eligibility/M001/verify; echo
