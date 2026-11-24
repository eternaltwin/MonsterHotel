param([string]$OutDir = 'out/server')
$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectDir
. (Join-Path $PSScriptRoot 'InitEnv.ps1')
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
haxe build-server-base.hxml -js (Join-Path $OutDir 'core.cjs')
if ($LASTEXITCODE -ne 0) { throw 'Server core compilation failed' }
