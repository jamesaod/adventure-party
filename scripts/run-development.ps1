param([string]$Mode='play')
$ErrorActionPreference='Stop'
$repoRoot=Split-Path -Parent $PSScriptRoot
$config=Get-Content -LiteralPath (Join-Path $repoRoot '.local/godot.json') -Raw | ConvertFrom-Json
& $config.node (Join-Path $PSScriptRoot 'run-godot.mjs') $Mode @args
exit $LASTEXITCODE
