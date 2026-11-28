# Phase 1 — Application foundation
Java 21, Spring Boot 3.4.5, Spring Cloud 2024.0.1, PostgreSQL 16. Candidate versions, not runtime-certified; review support/security before publication. Local synthetic data only.

## Run on macOS or Windows
Install Docker Desktop (Linux containers); from project root run `docker compose up -d --build`. Check `docker compose ps` and `docker compose logs`. On macOS run `bash scripts/validate.sh`; on Windows run `powershell -File scripts/validate.ps1` (subject to local execution policy). Stop with `docker compose down` (retains database).

## IntelliJ
Install JDK 21 and Maven 3.9 or use IntelliJ bundled Maven. Open root pom.xml, select JDK 21. Start only database with `docker compose up -d postgres`, then run each Application class (downstream, eligibility, gateway). Run `mvn clean verify` from root. Maven Wrapper is not included yet.

## APIs
- GET http://localhost:8080/api/eligibility — three synthetic records
- GET http://localhost:8080/api/eligibility/M001 — eligible true
- GET http://localhost:8080/api/eligibility/M002 — eligible false
- GET http://localhost:8080/api/eligibility/UNKNOWN — 404
- GET http://localhost:8080/api/eligibility/M001/verify — eligibility and downstream verification
- GET http://localhost:8080/actuator/health — UP (also 8081, 8082)

## Troubleshooting
Check Docker is running, ports 5432 and 8080–8082 are free, and database health. Inspect `docker compose logs eligibility-service`. Database initialization runs only on a fresh volume. `docker compose down -v` deletes local synthetic database data; use only if intentional. Default credentials are local demo credentials, not production secrets.

## Status
Source scaffold only. Maven/Docker unavailable in authoring environment; compilation, runtime, platform compatibility and integration tests not verified. Included tests are minimal; expand before Phase 1 sign-off. AI, telemetry stack, failure injection and remediation deferred.
