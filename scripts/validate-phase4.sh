#!/usr/bin/env bash
set -euo pipefail
bash scripts/validate-phase3.sh
python3 - <<'PY'
import json,time,urllib.request
url='http://localhost:8081/api/eligibility/self-healing/incidents'
for _ in range(180):
    with urllib.request.urlopen(url,timeout=5) as r: rows=json.load(r)
    matches=[x for x in rows if x['class_name'].endswith('.DemoExceptionController') and x['method_name']=='simulate']
    assert len(matches)==1,matches
    row=matches[0]
    if row['status']=='ANALYSIS_FAILED': raise SystemExit('FAIL: '+str(row['analysis_error']))
    if row['status']=='ANALYZED':
        a=json.loads(row['ai_analysis'])
        assert all(isinstance(a.get(k),str) and a[k].strip() for k in ('rootCause','evidence','recommendedFix')),a
        assert row['analyzed_at'] and row['analysis_attempts']>=1,row
        print(json.dumps(a,indent=2)); print('PASS: embedded Spring AI analysis persisted'); break
    time.sleep(5)
else: raise SystemExit('FAIL: AI analysis timed out')
PY
