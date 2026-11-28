# Phase 6 — automatic validation and PR submission

The embedded Spring AI worker is unchanged. A trusted host-side worker polls PostgreSQL for FIX_GENERATED incidents and runs the Phase 5 red/green validator in a disposable network-disabled container. It validates a fresh checkout of the configured GitHub base branch, checks the original defect source matches the candidate's original, and copies only the two generated Java files into the PR. It persists FIX_VALIDATED before pushing and PR_CREATED plus pr_url after GitHub returns a PR URL. No merge or deployment.

## Setup (macOS)
Use a dedicated private synthetic POC repository, not an employer repository. Commit the Phase 6 project baseline to its main branch (exclude credentials, .env, target, local IDE files). Install GitHub CLI and authenticate with `gh auth login`, then `gh auth setup-git`. Use a credential with access only to the POC repository if possible. The worker uses host credentials; never pass them into Docker. Inspect the baseline before publishing it.

Rebuild eligibility-service with the same flags as Phase 5. Preserve the healingwork and pgdata volumes. A new synthetic incident must reach FIX_GENERATED before the worker can process it. Use a separate Compose project for an independent demonstration.

```bash
APP_AI_ENABLED=true APP_DEMO_EXCEPTION_ENABLED=true APP_HEALING_ENABLED=true docker compose up -d --build --no-deps eligibility-service
export HEALING_GITHUB_REPO=saikamini/ai-observability-self-healing-poc
export HEALING_BASE_BRANCH=main
bash scripts/phase6-worker.sh --once
```

Omit --once to poll every ten seconds while the host worker is running. This is automatic processing, not a persistent system service. Start it only when authorized to create branches and PRs in the configured repository. It stops on failure. A failed or interrupted validation/PR is not automatically retried; inspect database status, remote branch and PR before any manual recovery. No automatic deletion or force push. The sandbox is a POC isolation boundary, not a guarantee against malicious generated code. Do not use real patient data or production repositories.

Check `curl -s http://localhost:8081/api/eligibility/self-healing/incidents` for PR_CREATED and pr_url. Verify the PR contains only EligibilityInput.java and GeneratedEligibilityInputTest.java and review the Maven output. Phase 6 runtime and GitHub integration have not been tested by the package author.
