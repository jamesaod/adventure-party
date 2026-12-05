$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$config = Get-Content -LiteralPath (Join-Path $repoRoot '.local/snow-v8.json') -Raw | ConvertFrom-Json
& $config.node (Join-Path $PSScriptRoot 'run-snow-v8.mjs') @args
exit $LASTEXITCODE
