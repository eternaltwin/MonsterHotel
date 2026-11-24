param(
    [switch]$Check
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir

$sourceBase = "$rootDir\third_party\WebGamesArchives\libs-haxe3\mt"
$destBase = "$rootDir\third_party\mt-source\mt"

$files = @(
    "Rand.hx",
    "RandList.hx",
    "Utf8.hx",
    "Process.hx",
    "Cooldown.hx",
    "Delayer.hx",
    "Metrics.hx",
    "Lib.hx",
    "deepnight/Color.hx",
    "deepnight/Lib.hx",
    "deepnight/Tweenie.hx",
    "deepnight/Cinematic.hx",
    "deepnight/HParticle.hx",
    "deepnight/MacroTools.hx",
    "deepnight/TinyProcess.hx",
    "deepnight/slb/BLib.hx",
    "deepnight/slb/HSprite.hx",
    "deepnight/slb/HSpriteBE.hx",
    "deepnight/slb/SpriteInterface.hx",
    "deepnight/slb/SpritePivot.hx",
    "deepnight/slb/AnimManager.hx",
    "deepnight/slb/assets/TexturePacker.hx",
    "data/GetText.hx"
)

if ($Check) {
    Write-Host "Verifying cached Motion Twin sources in $destBase..."
    $missing = @()
    foreach ($f in $files) {
        $p = "$destBase\$($f.Replace('/', '\'))"
        if (-not (Test-Path $p)) {
            $missing += $f
        } else {
            $h = (Get-FileHash -Path $p -Algorithm SHA256).Hash.Substring(0, 16)
            Write-Host " [OK] $f ($h)"
        }
    }
    if ($missing.Count -gt 0) {
        Write-Error "Missing cached MT sources: $($missing -join ', ')"
        exit 1
    }
    Write-Host "All MT cached sources verified."
    exit 0
}

# Copy files into cache
foreach ($f in $files) {
    $src = "$sourceBase\$($f.Replace('/', '\'))"
    $dst = "$destBase\$($f.Replace('/', '\'))"
    $dstDir = Split-Path -Parent $dst
    if (-not (Test-Path $dstDir)) {
        New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
    }
    if (Test-Path $src) {
        Copy-Item -Path $src -Destination $dst -Force
        $h = (Get-FileHash -Path $dst -Algorithm SHA256).Hash.Substring(0, 16)
        Write-Host "Cached $f ($h)"
    } else {
        Write-Warning "Source not found in repository: $src"
    }
}

Write-Host "FetchMtSources completed successfully."
exit 0
