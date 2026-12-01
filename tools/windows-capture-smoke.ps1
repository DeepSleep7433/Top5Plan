$ErrorActionPreference = 'Stop'
$app = Join-Path $env:LOCALAPPDATA 'Programs\T5\t5_plan.exe'
if (-not (Test-Path $app)) { throw "T5 app not found: $app" }
$out = Join-Path $env:TEMP 't5-ocr-smoke\capture-result.txt'
Remove-Item -Force $out -ErrorAction SilentlyContinue
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $app
$psi.Arguments = '--ocr-smoke'
$psi.UseShellExecute = $false
$psi.EnvironmentVariables['T5_OCR_SMOKE'] = '1'
$p = [System.Diagnostics.Process]::Start($psi)
if (-not $p.WaitForExit(30000)) {
  try { $p.Kill() } catch {}
  throw 'T5 capture smoke timed out'
}
if ($p.ExitCode -ne 0) {
  if (Test-Path $out) { Get-Content $out }
  throw "T5 capture smoke failed with exit code $($p.ExitCode)"
}
if (-not (Test-Path $out)) { throw 'T5 capture smoke did not write result' }
Get-Content $out
if (-not (Select-String -Path $out -Pattern 'screen_bytes=[1-9]') -or
    -not (Select-String -Path $out -Pattern 'cropped_bytes=[1-9]')) {
  throw 'T5 capture smoke produced empty files'
}
Write-Output 'windows-capture-smoke: OK'
