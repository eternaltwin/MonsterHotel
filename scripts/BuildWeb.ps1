param(
    [switch]$TestHooks,
    [string]$OutDir = 'out/web',
    [string]$ToolsDir = 'out/web'
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
. "$PSScriptRoot/InitEnv.ps1"
New-Item -ItemType Directory -Force -Path $OutDir,$ToolsDir | Out-Null
$extra = @()
if ($TestHooks) { $extra = @('-D','webtest') }
haxe build-web-base.hxml -js (Join-Path $OutDir 'game.js') @extra
if ($LASTEXITCODE -ne 0) { throw "Web compilation failed" }
$pakTool = Join-Path $ToolsDir 'pakbuild.hl'
haxe -lib heaps -lib hlsdl -lib hlopenal -main hxd.fmt.pak.Build -hl $pakTool
if ($LASTEXITCODE -ne 0) { throw "Resource packer compilation failed" }
hl $pakTool -res res -out (Join-Path $OutDir 'res')
if ($LASTEXITCODE -ne 0) { throw "Resource packaging failed" }
$audioTool = Join-Path $ToolsDir 'webaudio.hl'
haxe -cp src -lib heaps -lib hlsdl -lib hlopenal -main tools.WebAudioPack -hl $audioTool
if ($LASTEXITCODE -ne 0) { throw "Browser audio tool compilation failed" }
hl $audioTool (Join-Path $OutDir 'audio')
if ($LASTEXITCODE -ne 0) { throw "Browser audio conversion failed" }
Copy-Item -LiteralPath 'web/index.html','web/online.js','web/online.css' -Destination $OutDir -Force
