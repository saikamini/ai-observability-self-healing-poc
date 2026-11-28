$ErrorActionPreference = 'Stop'
foreach ($port in 8080,8081,8082) {
  $ready = $false
  for ($i=0; $i -lt 30; $i++) {
    try { $h=Invoke-RestMethod "http://localhost:$port/actuator/health"; if ($h.status -eq 'UP') { $ready=$true; break } } catch { }
    Start-Sleep -Seconds 2
  }
  if (-not $ready) { throw "Service $port not ready" }
}
Invoke-RestMethod http://localhost:8080/api/eligibility/M001/verify | ConvertTo-Json -Depth 5
