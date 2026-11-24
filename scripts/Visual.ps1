param(
    [Parameter(Mandatory = $true)]
    [string]$Main,
    [switch]$NoRun
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir
. "$scriptDir\InitEnv.ps1"

$testsOut = "$rootDir\out\tests"
if (-not (Test-Path $testsOut)) {
    New-Item -ItemType Directory -Path $testsOut -Force | Out-Null
}

$cleanName = ($Main -replace '\.', '_')
$hlTarget = "$testsOut\$cleanName.hl"

Write-Host "Compiling visual test: $Main -> $hlTarget..."
Push-Location $rootDir
try {
    haxe build-visual.hxml -main $Main -hl $hlTarget
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Compilation of $Main failed!"
        exit 1
    }
}
finally {
    Pop-Location
}

Write-Host "Compilation successful."

if (-not $NoRun) {
    Write-Host "Launching HashLink ($hlTarget)... Close window to finish."
    Push-Location $rootDir
    try {
        hl $hlTarget
    }
    finally {
        Pop-Location
    }
}

exit 0
