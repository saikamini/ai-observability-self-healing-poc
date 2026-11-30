#!/usr/bin/env bash
set -euo pipefail
id=$1; work=$2; mode=$3
[[ "$id" =~ ^[0-9]+$ && "$work" =~ ^/var/healing/incident-[0-9]+-[A-Za-z0-9]+$ ]]
repo=${HEALING_GITHUB_REPO:?}; base=${HEALING_BASE_BRANCH:-main}
[[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]
git check-ref-format "refs/heads/$base" >/dev/null
export GH_TOKEN=$(cat /run/secrets/github_token)
export GH_PROMPT_DISABLED=1 GIT_TERMINAL_PROMPT=0
main=services/eligibility-service/src/main/java/com/poc/eligibilityservice/EligibilityInput.java
testfile=services/eligibility-service/src/test/java/com/poc/eligibilityservice/GeneratedEligibilityInputTest.java
branch="ai-healing/incident-$id"
tmp=$(mktemp -d); cid=''
trap 'if [[ -n "$cid" ]]; then docker rm -f "$cid" >/dev/null 2>&1 || true; fi; rm -rf "$tmp"' EXIT
gh auth setup-git --hostname github.com >/dev/null
gh repo clone "$repo" "$tmp/repo" -- --branch "$base" --single-branch >&2
cd "$tmp/repo"
sha=$(git rev-parse HEAD)
patch_hash=$(cat "$work/candidate.java.txt" "$work/$testfile" | sha256sum | cut -d' ' -f1)
if [[ "$mode" == validate ]]; then
 cmp "$main" "$work/original.java.txt"
 [[ ! -e "$testfile" ]]
 mkdir "$tmp/candidate"
 git archive HEAD | tar -x -C "$tmp/candidate"
 mkdir -p "$tmp/candidate/$(dirname "$testfile")"
 for f in original.java.txt candidate.java.txt "$testfile"; do
   [[ -f "$work/$f" && ! -L "$work/$f" ]]
   cp "$work/$f" "$tmp/candidate/$f"
 done
 cid=$(docker create --network none --cap-drop ALL --security-opt no-new-privileges --memory 2g --cpus 2 --pids-limit 256 --entrypoint bash ai-self-healing-eligibility:local /opt/poc/scripts/embedded-validate.sh)
 docker cp "$tmp/candidate" "$cid:/candidate"
 docker start -a "$cid" >&2
 [[ $(docker inspect -f '{{.State.ExitCode}}' "$cid") == 0 ]]
 printf '%s:%s\n' "$sha" "$patch_hash"
elif [[ "$mode" == publish ]]; then
 [[ "$sha:$patch_hash" == "$4" ]]
 cmp "$main" "$work/original.java.txt"
 [[ ! -e "$testfile" ]]
 # Never overwrite an existing branch; reconcile existing PR manually on conflict.
 git switch -c "$branch" >&2
 cp "$work/candidate.java.txt" "$main"
 cp "$work/$testfile" "$testfile"
 git add -- "$main" "$testfile"
 git -c user.name='POC AI Healing' -c user.email='ai-healing@users.noreply.github.com' commit -m "Fix eligibility null handling (incident $id)" >&2
 git push origin "HEAD:refs/heads/$branch" >&2
 gh pr create --repo "$repo" --base "$base" --head "$branch" --title "AI healing: eligibility incident $id" --body "Synthetic incident $id. AI-generated correction and regression test passed isolated Maven validation. Human review required."
else exit 2; fi
