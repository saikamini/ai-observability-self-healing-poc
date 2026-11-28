$ErrorActionPreference = 'Stop'
& "$PSScriptRoot/validate.ps1"
$ready = Invoke-WebRequest http://localhost:3100/ready -UseBasicParsing
try { $r = Invoke-WebRequest http://localhost:8080/api/eligibility/demo/exception -UseBasicParsing; throw 'Expected HTTP 500' } catch { $r = $_.Exception.Response; if (!$r -or [int]$r.StatusCode -ne 500) { throw } }
$id = [string]($r.Headers.GetValues('X-Correlation-ID') | Select-Object -First 1)
if (!$id) { throw 'Missing correlation ID' }
$q = '{service="eligibility-service"} |= "' + $id + '" |= "POC_DEMO_EXCEPTION"'
$url = 'http://localhost:3100/loki/api/v1/query_range?query=' + [uri]::EscapeDataString($q)
for ($i=0; $i -lt 30; $i++) { $body = (Invoke-WebRequest $url -UseBasicParsing).Content; if ($body.Contains('IllegalStateException') -and $body.Contains('DemoExceptionController')) { Write-Host "PASS: centralized exception $id"; exit 0 }; Start-Sleep 2 }
throw 'Exception not found in Loki'
