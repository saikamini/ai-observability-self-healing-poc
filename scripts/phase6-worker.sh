#!/usr/bin/env bash
# Run on trusted operator host, never inside the generated-code sandbox.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${HEALING_GITHUB_REPO:?Set owner/repository for a dedicated POC repository}"
[[ "$HEALING_GITHUB_REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]
root=$PWD
base=${HEALING_BASE_BRANCH:-main}
git check-ref-format "refs/heads/$base" >/dev/null
command -v gh >/dev/null; gh auth status --hostname github.com
gh repo view "$HEALING_GITHUB_REPO" --json nameWithOwner --jq .nameWithOwner
sql(){ docker compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U poc -d eligibility -Atq -c "$1"; }
main=services/eligibility-service/src/main/java/com/poc/eligibilityservice/EligibilityInput.java
testfile=services/eligibility-service/src/test/java/com/poc/eligibilityservice/GeneratedEligibilityInputTest.java
process() (
 set -euo pipefail
 id=$1; work=$2
 [[ "$id" =~ ^[0-9]+$ && "$work" =~ ^/var/healing/incident-[0-9]+-[A-Za-z0-9]+$ ]]
 tmp=$(mktemp -d); stage=VALIDATION
 trap 'rc=$?; rm -rf "$tmp"; if ((rc != 0)); then sql "UPDATE embedded_healing_incidents SET fix_status=CASE WHEN fix_status= '\''FIX_VALIDATING'\'' THEN '\''FIX_FAILED'\'' ELSE fix_status END, fix_error= '\''Phase6 ${stage} failed; inspect worker output'\'' WHERE incident_id=$id" || true; fi' EXIT
 claimed=$(sql "UPDATE embedded_healing_incidents SET fix_status='FIX_VALIDATING',fix_error=NULL WHERE incident_id=$id AND fix_status='FIX_GENERATED' RETURNING incident_id")
 [[ "$claimed" == "$id" ]] || exit 0
 mkdir "$tmp/candidate"
 for f in original.java.txt candidate.java.txt "$testfile"; do
   mkdir -p "$tmp/candidate/$(dirname "$f")"
   docker compose cp "eligibility-service:$work/$f" "$tmp/candidate/$f"
   [[ -f "$tmp/candidate/$f" && ! -L "$tmp/candidate/$f" ]]
 done
 gh repo clone "$HEALING_GITHUB_REPO" "$tmp/repo" -- --branch "$base" --single-branch
 cd "$tmp/repo"
 cmp "$main" "$tmp/candidate/original.java.txt"
 [[ ! -e "$testfile" ]]
 # Validate exact Git base plus candidate, not arbitrary files from the AI workspace.
 git archive HEAD | tar -x -C "$tmp/candidate"
 cp "$tmp/candidate/original.java.txt" "$tmp/candidate/$main"
 # Preserve candidate bytes outside the sandbox's writable filesystem.
 cd "$root"
 image=$(docker compose images -q eligibility-service | head -1)
 [[ -n "$image" ]]
 bash scripts/phase6-validate-candidate.sh "$tmp/candidate" "$image"
 sql "UPDATE embedded_healing_incidents SET fix_status='FIX_VALIDATED',fix_error=NULL WHERE incident_id=$id AND fix_status='FIX_VALIDATING'"
 stage=PR
 cd "$tmp/repo"
 branch="ai-healing/incident-$id"
 git switch -c "$branch"
 cp "$tmp/candidate/candidate.java.txt" "$main"
 cp "$tmp/candidate/$testfile" "$testfile"
 git add -- "$main" "$testfile"
 git -c user.name='POC AI Healing' -c user.email='ai-healing@users.noreply.github.com' commit -m "Fix eligibility null handling (incident $id)"
 git push origin "HEAD:refs/heads/$branch"
 url=$(gh pr create --repo "$HEALING_GITHUB_REPO" --base "$base" --head "$branch" --title "AI healing: eligibility incident $id" --body "Synthetic incident $id: NullPointerException in EligibilityInput.isValid when memberId is null. Embedded AI generated the correction and regression test. Offline Maven red/green and independent contract validation passed. Human review required; no automatic merge or deployment.")
 [[ "$url" =~ ^https://github.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+$ ]]
 cd "$root"
 sql "UPDATE embedded_healing_incidents SET fix_status='PR_CREATED',fix_error=NULL,pr_url='$url' WHERE incident_id=$id AND fix_status='FIX_VALIDATED'"
 printf 'PASS: %s\n' "$url"
)
# Keep SQL execution anchored to the Compose project even after changing directories.
export COMPOSE_FILE="$PWD/compose.yaml"
sql 'ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS pr_url TEXT' >/dev/null
while :; do
 row=$(sql "SELECT incident_id || '|' || fix_workspace FROM embedded_healing_incidents WHERE fix_status='FIX_GENERATED' AND class_name='com.poc.eligibilityservice.EligibilityInput' ORDER BY incident_id LIMIT 1")
 if [[ -n "$row" ]]; then
   IFS='|' read -r id work <<< "$row"
   # Separate process preserves errexit semantics; stop on any failure.
   process "$id" "$work"
 fi
 [[ "${1:-}" == --once ]] && break
 sleep 10
done
