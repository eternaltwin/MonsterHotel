$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot/InitEnv.ps1"
haxe build-tests.hxml -main tests.visual.WebLayoutFixture
if ($LASTEXITCODE -ne 0) { throw 'Fixture failed' }
node --test tests/web-layout/layout.test.mjs
if ($LASTEXITCODE -ne 0) { throw 'Browser layout tests failed' }
