$ErrorActionPreference='Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot/InitEnv.ps1"
New-Item -ItemType Directory -Force -Path out/tests | Out-Null
haxe build-tests.hxml -main tests.LocalizationStringTest
if ($LASTEXITCODE -ne 0) { throw 'Localization interpreter test failed' }
haxe -cp src/compat -cp . -resource res/lang/en.mo@en -main tests.LocalizationStringTest -js out/tests/localization.cjs
if ($LASTEXITCODE -ne 0) { throw 'Localization JS compilation failed' }
node out/tests/localization.cjs
if ($LASTEXITCODE -ne 0) { throw 'Localization JS test failed' }
haxe -cp src/compat -cp . -main tests.LocalizationStringTest -hl out/tests/localization.hl
if ($LASTEXITCODE -ne 0) { throw 'Localization HL compilation failed' }
hl out/tests/localization.hl
if ($LASTEXITCODE -ne 0) { throw 'Localization HL test failed' }
