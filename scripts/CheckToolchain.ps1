param(
    [ValidateSet("Core", "HL", "Windows", "Android")]
    [string]$Target = "HL"
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir
. "$scriptDir\InitEnv.ps1"

$lockFile = "$rootDir\planning\dependencies.lock.json"
if (-not (Test-Path $lockFile)) {
    Write-Error "Dependencies lock file not found: $lockFile"
    exit 1
}

$lock = Get-Content $lockFile -Raw | ConvertFrom-Json
$missing = @()

# 1. Check Haxe
$haxeExe = $lock.haxe.path
if (-not (Test-Path $haxeExe)) {
    $missing += "Haxe executable missing at $haxeExe"
} else {
    $haxeVersion = & $haxeExe --version 2>&1
    if ($haxeVersion.Trim() -ne $lock.haxe.version) {
        $missing += "Haxe version mismatch: expected $($lock.haxe.version), got $haxeVersion"
    } else {
        Write-Host "Haxe: $haxeVersion ($haxeExe) [OK]"
    }
}

if ($Target -in @("HL", "Windows", "Android")) {
    # 2. Check Neko
    $nekoExe = $lock.neko.path
    if (-not (Test-Path $nekoExe)) {
        $missing += "Neko executable missing at $nekoExe"
    } else {
        $nekoVersion = & $nekoExe -version 2>&1
        Write-Host "Neko: $nekoVersion ($nekoExe) [OK]"
    }

    # 3. Check HashLink
    $hlExe = $lock.hashlink.path
    if (-not (Test-Path $hlExe)) {
        $missing += "HashLink executable missing at $hlExe"
    } else {
        $hlVersion = & $hlExe --version 2>&1
        if ($hlVersion.Trim() -ne $lock.hashlink.version) {
            $missing += "HashLink version mismatch: expected $($lock.hashlink.version), got $hlVersion"
        } else {
            Write-Host "HashLink: $hlVersion ($hlExe) [OK]"
        }
    }

    # 4. Check Haxelibs
    foreach ($prop in $lock.haxelibs.PSObject.Properties) {
        $libName = $prop.Name
        $expectedVer = $prop.Value
        $check = haxelib path $libName 2>&1
        if ($LASTEXITCODE -ne 0) {
            $missing += "Haxelib '$libName' missing"
        } else {
            Write-Host "Haxelib $libName ($expectedVer) [OK]"
        }
    }
}

if ($Target -in @("Windows")) {
    $gccExe = $lock.native.gcc
    if (-not (Test-Path $gccExe)) {
        $missing += "GCC executable missing at $gccExe"
    } else {
        $gccVer = & $gccExe --version | Select-Object -First 1
        Write-Host "GCC: $gccVer ($gccExe) [OK]"
    }
}

if ($missing.Count -gt 0) {
    Write-Host "Toolchain verification failed for target $Target :" -ForegroundColor Red
    foreach ($m in $missing) {
        Write-Host " - $m" -ForegroundColor Red
    }
    exit 1
}

Write-Host "Toolchain OK for target $Target" -ForegroundColor Green
exit 0
