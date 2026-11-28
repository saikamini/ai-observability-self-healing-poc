# Phase 2 — centralized exception logging
Overlay these files on the existing project (review local changes first). Keep the existing Compose project name and database volume. Do not run down -v.

macOS: `APP_DEMO_EXCEPTION_ENABLED=true docker compose up -d --build`

Windows PowerShell: `$env:APP_DEMO_EXCEPTION_ENABLED='true'; docker compose up -d --build`

Run `bash scripts/validate-phase2.sh` on macOS. On Windows use PowerShell 7 and `pwsh -File scripts/validate-phase2.ps1`.

Loki: http://localhost:3100/ready. The synthetic exception endpoint is disabled by default; enable only for local tests. Logs use Spring Boot 3.4 native Logstash JSON and servlet MDC; gateway uses structured key/value logging instead of thread-local MDC. Docker Desktop must use Linux containers. Alloy requires Docker socket access (read-only mount does not make Docker API read-only); local trusted POC only. Do not use real patient data or secrets. Loki is unauthenticated and published only on loopback. No AI or GitHub changes in this phase. Runtime validation pending.
