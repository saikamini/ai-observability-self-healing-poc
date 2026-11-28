#!/usr/bin/env bash
set -euo pipefail
phase2=$(bash scripts/validate-phase2.sh)
printf '%s\n' "$phase2"
export PHASE2_ID="${phase2##*correlationId=}"
python3 - <<'PY'
import json,time,urllib.request,urllib.error,os
base='http://localhost:8081/api/eligibility/self-healing/incidents'
def rows():
    with urllib.request.urlopen(base,timeout=5) as r: return json.load(r)
def demo():
    return [r for r in rows() if r['exception_type']=='java.lang.IllegalStateException' and r['class_name'].endswith('.DemoExceptionController') and r['method_name']=='simulate']
# Phase 2 generated one occurrence; wait for it before taking baseline.
for _ in range(30):
    old=demo()
    if len(old)==1 and old[0]['correlation_id']==os.environ['PHASE2_ID']: break
    time.sleep(1)
else: raise SystemExit('FAIL: no demo incident')
assert len(old)==1,old
before=old[0]['occurrence_count']
# Direct service calls avoid gateway correlation header duplication.
import uuid
ids=[str(uuid.uuid4()) for _ in range(3)]
for cid in ids+[ids[-1]]:
    req=urllib.request.Request('http://localhost:8081/api/eligibility/demo/exception',headers={'X-Correlation-ID':cid})
    try: urllib.request.urlopen(req,timeout=5)
    except urllib.error.HTTPError as e: assert e.code==500,e.code
    else: raise SystemExit('FAIL: expected HTTP 500')
for _ in range(30):
    current=demo()
    if len(current)==1 and current[0]['occurrence_count']>=before+3: break
    time.sleep(1)
else: raise SystemExit('FAIL: occurrences not recorded')
time.sleep(2)
current=demo(); assert len(current)==1,current
r=current[0]; assert r['occurrence_count']==before+3,r
assert r['correlation_id']==ids[-1] and r['status'] in ('DETECTED','ANALYZED','ANALYSIS_FAILED') and 'POC_DEMO_EXCEPTION' in r['stack_trace'],r
print('PASS: embedded detection, three unique occurrences, duplicate suppressed, one incident')
PY
