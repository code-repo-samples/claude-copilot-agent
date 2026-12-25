# Checks the install and estimates always-on token cost (rough: chars / 4).
param([string]$Target = (Join-Path $env:USERPROFILE '.copilot'))
$fail = 0
$g = Join-Path $Target 'instructions\global.instructions.md'
if (-not (Test-Path $g)) { Write-Host 'MISSING global.instructions.md - run install.ps1'; exit 1 }
$always = [math]::Round((Get-Item $g).Length / 4); $meta = 0
$skills = Get-ChildItem (Join-Path $Target 'skills') -Directory
foreach ($s in $skills) {
  $file = Join-Path $s.FullName 'SKILL.md'
  if (-not (Test-Path $file)) { Write-Host "MISSING SKILL.md in $($s.Name)"; $fail++; continue }
  $lines = Get-Content $file
  $name = ($lines | Where-Object { $_ -match '^name:' } | Select-Object -First 1) -replace '^name:\s*', ''
  $desc = ($lines | Where-Object { $_ -match '^description:' } | Select-Object -First 1) -replace '^description:\s*', ''
  $manual = [bool]($lines | Where-Object { $_ -match '^disable-model-invocation:\s*true' })
  if ($name -ne $s.Name) { Write-Host "NAME MISMATCH: $($s.Name) vs $name"; $fail++ }
  if (-not $desc) { Write-Host "NO DESCRIPTION: $($s.Name)"; $fail++ }
  if (-not $manual) { $meta += [math]::Round(($name.Length + $desc.Length) / 4) }
}
Write-Host "Skills: $($skills.Count) | approx always-on tokens: ~$($always + $meta)"
$srv = Join-Path $Target 'k6-toolkit\server'
$vpy = Join-Path $Target 'k6-toolkit\.venv\Scripts\python.exe'
if (-not (Test-Path (Join-Path $srv 'server.py'))) { Write-Host 'MISSING MCP server files'; $fail++ }
elseif (-not (Test-Path $vpy)) {
  Write-Host 'No virtual environment: checking the no-MCP command line instead'
  $py = @('py', 'python', 'python3') | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue } | Select-Object -First 1
  if (-not $py) { Write-Host 'Python not found: Copilot can only use the built-in template (route C)' }
  else {
    & $py (Join-Path $srv 'cli.py') --help | Out-Null
    if ($LASTEXITCODE) { Write-Host 'cli.py failed to start'; $fail++ } else { Write-Host 'No-MCP command line OK' }
  }
}
else {
  Push-Location $srv
  & $vpy -c "import server; print('MCP server imports OK')" 2>&1 | ForEach-Object { Write-Host $_ }
  if ($LASTEXITCODE) { $fail++ }
  Pop-Location
}
if (Get-Command k6 -ErrorAction SilentlyContinue) { Write-Host ('k6: ' + (k6 version)) } else { Write-Host 'k6 not on PATH' }
if ($fail) { Write-Host "$fail problem(s)"; exit 1 } else { Write-Host 'OK' }
