# AI-Driven Application Self-Healing Microservices

A Java 21 proof of concept demonstrating a microservice with embedded AI intelligence that detects application exceptions, analyzes their root cause, generates a code correction and regression test, validates the correction, and automatically opens a GitHub pull request. Human review, merge and deployment remain separate steps.

## Architecture

```mermaid
flowchart TD
    Client --> Gateway[API Gateway :8080]
    Gateway --> E[Eligibility Service :8081]
    E --> D[Downstream Service :8082]
    subgraph Embedded[Embedded self-healing in Eligibility Service]
      C[CorrelationFilter] --> I[IncidentCapture / IncidentService]
      A[AiAnalysisWorker] --> H[SelfHealingWorker]
      H --> O[SelfHealingOrchestrator]
    end
    E -->|Unhandled exception| C
    I -->|Audit insert and deduplication| P[(PostgreSQL)]
    I -->|Asynchronous direct dispatch| A
    A -->|Spring AI ChatClient| L[Ollama / Qwen2.5-Coder 7B]
    L -->|Root cause and recommendation| A
    H <-->|Source correction and JUnit test| L
    A -->|ANALYZED| P
    H -->|FIX_GENERATED| P
    O --> V[Disposable Maven validation container]
    V -->|Tests pass| G[Git branch / commit / push]
    G --> PR[GitHub pull request]
    O -->|Status and PR URL| P
    PR --> R[Human review / merge / deploy]
    E --> Logs[Structured application logs]
    Gateway --> Logs
    D --> Logs
    Logs --> Alloy[Grafana Alloy]
    Alloy --> Loki[Loki]
```

Alloy and Loki provide centralized logging. They do not trigger the AI workflow. There is no separate AI microservice or continuously running host publication worker. Spring AI is embedded in the eligibility service; Ollama serves the model. Java controls the workflow and invokes trusted validation and publication scripts. The model does not directly execute Git or Maven.

## Exact exception-to-PR flow

1. A request reaches the eligibility service. `CorrelationFilter` assigns or propagates a correlation ID, logs an unhandled exception, calls `IncidentService.capture`, and rethrows the exception. The original request is not repaired in place.
2. `IncidentCapture` extracts root exception details and a fingerprint. `IncidentService` asynchronously persists the incident in PostgreSQL with `status=DETECTED`. Repeated fingerprints update occurrence counts; duplicate fingerprint/correlation-ID pairs are suppressed. Successful requests do not create incident records.
3. For a newly registered fingerprint, `IncidentService` immediately dispatches the captured exception to a bounded background executor, which directly calls `AiAnalysisWorker`. It reads the relevant Java source from `/opt/poc/source`, sends the source and exception evidence through Spring AI `ChatClient` to Ollama, and receives structured root cause, evidence and recommended fix. PostgreSQL stores the analysis and `status=ANALYZED`.
4. The executor directly calls `SelfHealingWorker` with the captured exception and returned analysis. For the supported `EligibilityInput.isValid` null-pointer defect, it records `FIX_GENERATING`, creates a workspace under `/var/healing/incident-...`, and calls the model again to generate complete corrected Java source and a JUnit 5 regression test. It saves `original.java.txt`, `candidate.java.txt` and `GeneratedEligibilityInputTest.java`, then sets `FIX_GENERATED`.
5. The executor directly calls `SelfHealingOrchestrator` with the generated workspace when publication is enabled. It records `FIX_VALIDATING`. It invokes `scripts/embedded-publish.sh` in validation mode, which clones the configured remote base branch, checks that the original source matches, and launches a disposable validation container.
6. `scripts/embedded-validate.sh` runs offline Maven tests. The generated regression test must fail on the original code with a NullPointerException. The corrected code must pass the module tests and an independent contract test (null, empty and whitespace return false; nonblank returns true). The validation container has no network, GitHub token or Docker socket. On success the orchestrator records `FIX_VALIDATED`.
7. The orchestrator invokes `embedded-publish.sh` in publication mode. It checks the base commit and candidate hash against the validated values, creates `ai-healing/incident-<id>`, commits only the corrected source and generated regression test, pushes the branch and invokes `gh pr create`. The PR uses the configured GitHub credentials; the commit author is `POC AI Healing`.
8. The orchestrator stores `fix_status=PR_CREATED` and `pr_url` in PostgreSQL. No manual worker invocation is required. The PR is not automatically merged or deployed.

There are no scheduled database scans. The initial atomic INSERT/UPDATE RETURNING supplies the incident ID and suppresses duplicate fingerprints; subsequent stages pass Java objects directly and write audit status. PostgreSQL must be available for registration and audit writes. AI analysis retries up to three times in the same task. CPU inference and Maven validation can take several minutes. The bounded in-memory queue is not durable; interrupted tasks and pre-existing incidents are not automatically replayed.

## Technology stack

| Component | Technology |
|---|---|
| Application | Java 21, Spring Boot 3.4.5, Spring Cloud 2024.0.1 |
| AI integration | Spring AI, Ollama 0.9.6, `qwen2.5-coder:7b` |
| Persistence | PostgreSQL 16 |
| Logging | Logback structured JSON, Grafana Alloy 1.8.3, Loki 3.4.2 |
| Build and validation | Maven 3.9.9, JUnit 5, Docker |
| Publication | Git, GitHub CLI |
| Runtime | Docker Compose, Linux containers |

## Run locally

Prerequisites: Docker Desktop, Git, authenticated GitHub CLI, Bash (macOS), sufficient memory and disk for the local model (approximately 4.7 GB download). Use a dedicated local Docker environment and synthetic data only. Windows end-to-end publication is not yet validated.

From the repository root, ensure all three `services/*/pom.xml` files exist and the intended baseline is committed and pushed to the configured base branch. Do not run the legacy Phase 6 host worker concurrently.

```bash
gh auth status
gh api user --jq .login
export HEALING_GITHUB_REPO=saikamini/ai-observability-self-healing-poc
export HEALING_BASE_BRANCH=main
```

Use a repository-scoped GitHub token with Contents and Pull requests write permissions (and repository read access). Store it in a protected file outside the repository. For the local CLI-authenticated demonstration, the existing token can be exported as follows; it may have broader permissions than necessary.

```bash
mkdir -p ~/.config/ai-self-healing
(umask 077; gh auth token > ~/.config/ai-self-healing/github-token)
chmod 600 ~/.config/ai-self-healing/github-token
export HEALING_TOKEN_FILE="$HOME/.config/ai-self-healing/github-token"
```

Never print, commit or include this token in logs or archives.

Start Ollama and download the model if not already available:

```bash
docker compose up -d ollama
docker compose exec ollama ollama pull qwen2.5-coder:7b
docker compose exec ollama ollama list
```

Start the full POC with automatic publication enabled:

```bash
APP_AI_ENABLED=true \
APP_DEMO_EXCEPTION_ENABLED=true \
APP_HEALING_ENABLED=true \
docker compose -f compose.yaml -f compose.publish.yaml up -d --build
```

The publication override sets `APP_PUBLICATION_ENABLED=true`, mounts the token as a Compose secret and provides Docker socket access to the trusted eligibility container. The default Compose file disables publication. Keep the override and environment flags for subsequent rebuilds. For an already-running stack, append `--no-deps eligibility-service` to rebuild only eligibility.

```bash
docker compose ps
curl -fsS http://localhost:8081/actuator/health
docker compose logs -f eligibility-service
```

## Demonstrate the self-healing flow

The intentionally defective method is:

```java
public boolean isValid(String memberId) {
    return !memberId.trim().isEmpty();
}
```

Trigger the synthetic defect:

```bash
curl -i http://localhost:8081/api/eligibility/demo/input
```

The request fails because `memberId` is null. The AI workflow continues asynchronously. The expected correction is null-safe validation, but the actual candidate is generated by the model, not hardcoded. Inspect the PR to see the generated code and test.

### Inspect incidents in PostgreSQL

Connect DBeaver using host `localhost`, port `5433`, database `eligibility`, username `poc`, password `poc-local-only`, schema `public`. These are local demo database credentials only.

```sql
SELECT incident_id, exception_type, exception_message, class_name,
       method_name, line_number, correlation_id, occurrence_count,
       status, analysis_attempts, analysis_error,
       ai_analysis->>'rootCause' AS root_cause,
       ai_analysis->>'evidence' AS evidence,
       ai_analysis->>'recommendedFix' AS recommended_fix,
       fix_status, fix_error, fix_workspace, pr_url
FROM public.embedded_healing_incidents
ORDER BY incident_id DESC;
```

| Column | Successful progression |
|---|---|
| `status` | DETECTED → ANALYZED |
| `fix_status` | NULL → FIX_GENERATING → FIX_GENERATED → FIX_VALIDATING → FIX_VALIDATED → PR_CREATED |
| `pr_url` | GitHub PR URL after publication |

Failure states include `ANALYSIS_FAILED`, `FIX_FAILED` and `PR_FAILED`. Inspect error columns and service logs. Interrupted operations require manual reconciliation; do not blindly reset statuses or overwrite remote branches. A repeated request with the same fingerprint does not automatically start a new healing cycle.

```bash
curl -fsS http://localhost:8081/api/eligibility/self-healing/incidents
gh pr list --repo "$HEALING_GITHUB_REPO" --state open
```

Review the PR's Files changed tab. Confirm the correction and regression test, check the PR URL against PostgreSQL, and verify no unrelated changes. Merge and deploy only after human approval; then repeat the original request and verify recovery. Post-deployment recovery is not yet certified.

## Service endpoints

| Service | Host endpoint |
|---|---|
| API Gateway | http://localhost:8080 |
| Eligibility | http://localhost:8081 |
| Downstream | http://localhost:8082 |
| PostgreSQL | localhost:5433 |
| Loki | http://localhost:3100 |
| Ollama | Internal Compose endpoint `http://ollama:11434` |

Business APIs through the gateway: `GET /api/eligibility`, `GET /api/eligibility/M001`, `GET /api/eligibility/M002`, `GET /api/eligibility/UNKNOWN` (404), `GET /api/eligibility/M001/verify`. Application health: `/actuator/health` on ports 8080–8082.

## Stop and troubleshoot

```bash
docker compose -f compose.yaml -f compose.publish.yaml down
```

Stop only when validation/publication is idle. Named volumes retain incident data, workspaces and Ollama models. Do not use `down -v` unless intentional data deletion is required. If Maven reports missing child modules, verify all three service POM files exist and the build context is the repository root. For AI delays check Ollama model availability and eligibility logs. For publication failures inspect `fix_error`, the remote branch and existing PRs before retrying.

## Scope, security and validation status

- The current automatic correction supports only the synthetic `EligibilityInput.isValid` NullPointerException. General exception capture and RCA do not imply arbitrary automatic code repair.
- The trusted eligibility container has Docker socket access, granting powerful host-equivalent Docker control. This is not a production-safe architecture. The generated code executes in a restricted disposable container, but that isolation is not a complete security guarantee.
- Use synthetic source and data only, particularly with a public repository. Do not send patient data, credentials or sensitive production logs to the model or GitHub.
- Atomic fingerprint registration prevents duplicate dispatch for the same fingerprint. Publication uses a deterministic branch and does not force-push; crash recovery and complete duplicate prevention are not certified.
- Earlier foundation, centralized logging, incident detection, RCA and candidate validation were exercised locally. Automatic PR creation with the embedded orchestrator has been reported successful on macOS. The event-driven refactor has not yet been compiled or runtime-tested. Final PR contents, persisted PR URL, fresh end-to-end replay, post-deployment recovery and Windows compatibility remain to be verified.
- No automatic merge, deployment, infrastructure remediation, Prometheus, Grafana dashboards, Jaeger or OpenTelemetry instrumentation is required for this POC.

Historical phase documentation and scripts are retained for reference. The current automatic publication path is `SelfHealingOrchestrator` → `embedded-publish.sh` → `embedded-validate.sh` / GitHub CLI, not the legacy `phase6-worker.sh`.
