param(
    [string]$Target = "out/tests/test_render.hl"
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir

. "$scriptDir\InitEnv.ps1"

$hlExe = "$rootDir\.tools\hashlink\hl.exe"

$proc = Start-Process -FilePath $hlExe -ArgumentList $Target -WorkingDirectory $rootDir -PassThru
Write-Host "Started process $($proc.Id) for $Target"

Start-Sleep -Seconds 2

try {
    powershell -NoProfile -File "$scriptDir\CaptureWindow.ps1" -ProcessName "hl" -OutFile "$rootDir\scratch\test_render.png"
}
finally {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
}
