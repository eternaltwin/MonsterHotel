<#
.SYNOPSIS
    Packages MonsterHotel into a self-contained, standalone Windows x64 SDL/OpenGL distribution directory.

.DESCRIPTION
    Copies the current out\MonsterHotel.exe, the loader-required hlsdl runtime
    DLLs/HDLLs from .tools/hashlink, and a mirrored res/ tree into the target
    directory.

    Freshness is enforced: the source exe's PE header timestamp must be less
    than 30 minutes old or be at least as new as out\c\main.c. A stale source
    exe is rebuilt with BuildWindows.ps1 -NoRun -NoLaunch before copying.
    With -SkipBuild, packaging aborts instead of silently shipping stale
    binaries.

    Validates that the resulting package is completely self-contained with no
    reliance on developer tools or PATH variables.

.PARAMETER OutDir
    Target directory for the packaged distribution (defaults to "dist-gl").
    Supports relative or absolute paths (e.g. "dist-gl", "out/dist").

.PARAMETER Clean
    When set, clears the destination directory before packaging.

.PARAMETER Run
    When set, launches the packaged dist-gl\MonsterHotel.exe interactively after
    a successful package. Combine with -Clean for the single-command
    clean+build+package+run workflow.

.PARAMETER TestRun
    When set, executes the packaged binary in a clean environment (stripped PATH).

    This is an automated smoke test, not a gameplay launch. If the exe was
    compiled with the compile-time define -D auto_exit (BuildWindows.ps1
    -AutoExit), it must terminate by itself and exit 0. Without auto_exit the
    script runs a boot smoke test: it launches the packaged exe, waits up to
    TimeoutSeconds, stops it, and requires the captured stdout to show
    "[Boot] Title scene displayed successfully." on h3d.impl.GlDriver with no
    render/scene failure. auto_exit is never a runtime argument.

.PARAMETER TimeoutSeconds
    Timeout for the TestRun execution (defaults to 10 seconds).

.PARAMETER SkipBuild
    Never invoke BuildWindows.ps1. Packaging aborts if out\MonsterHotel.exe is
    missing or its PE timestamp is stale.
#>
param(
    [string]$OutDir = "dist-gl",
    [switch]$Clean,
    [switch]$Run,
    [switch]$TestRun,
    [int]$TimeoutSeconds = 10,
    [switch]$SkipBuild
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir

function Invoke-FreshBuild {
    $buildScript = Join-Path $scriptDir "BuildWindows.ps1"
    if (-not (Test-Path -LiteralPath $buildScript)) {
        Write-Error "BuildWindows.ps1 not found at $buildScript"
        exit 1
    }
    Write-Host "  Running BuildWindows.ps1 -NoRun -NoLaunch..." -ForegroundColor Yellow
    & powershell -NoProfile -ExecutionPolicy Bypass -File $buildScript -NoRun -NoLaunch
    if ($LASTEXITCODE -ne 0) {
        Write-Error "BuildWindows.ps1 failed with exit code $LASTEXITCODE"
        exit 1
    }
}

function Get-PeTimestampUtc {
    param([string]$Path)
    $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try {
        $reader = New-Object System.IO.BinaryReader($stream)
        $stream.Position = 0x3C
        $peOffset = $reader.ReadInt32()
        if ($peOffset -le 0 -or ($peOffset + 12) -gt $stream.Length) { return $null }
        $stream.Position = $peOffset
        if ($reader.ReadUInt32() -ne 0x00004550) { return $null }
        $stream.Position = $peOffset + 8
        $stamp = $reader.ReadUInt32()
        if ($stamp -eq 0) { return $null }
        return [DateTimeOffset]::FromUnixTimeSeconds([int64]$stamp).UtcDateTime
    }
    finally {
        $stream.Dispose()
    }
}

function Get-ExeFreshness {
    param([string]$ExePath, [string]$MainCPath)
    $peTimestamp = Get-PeTimestampUtc -Path $ExePath
    if (-not $peTimestamp) {
        return [pscustomobject]@{
            IsFresh        = $false
            PeTimestamp    = $null
            MainCTimestamp = $null
            Reason         = "no readable PE header timestamp"
        }
    }

    $mainCTimestamp = if (Test-Path -LiteralPath $MainCPath) { (Get-Item -LiteralPath $MainCPath).LastWriteTimeUtc } else { $null }
    $ageMinutes = ((Get-Date).ToUniversalTime() - $peTimestamp).TotalMinutes
    # Fresh when linked recently, or when the PE stamp is at least as new as the
    # generated C source. -2 s absorbs filesystem timestamp granularity.
    $isRecent = ($ageMinutes -ge -5) -and ($ageMinutes -lt 30)
    $matchesMainC = $mainCTimestamp -and ($peTimestamp -ge $mainCTimestamp.AddSeconds(-2))

    $reason = if ($isRecent) {
        "PE timestamp is $([Math]::Round($ageMinutes, 1)) min old (<30 min)"
    } elseif ($matchesMainC) {
        "PE timestamp matches out\c\main.c"
    } else {
        $mainText = if ($mainCTimestamp) { $mainCTimestamp.ToString('yyyy-MM-dd HH:mm:ss') + ' UTC' } else { 'out\c\main.c missing' }
        "PE timestamp $($peTimestamp.ToString('yyyy-MM-dd HH:mm:ss')) UTC is neither <30 min old nor >= out\c\main.c ($mainText)"
    }

    return [pscustomobject]@{
        IsFresh        = [bool]($isRecent -or $matchesMainC)
        PeTimestamp    = $peTimestamp
        MainCTimestamp = $mainCTimestamp
        Reason         = $reason
    }
}

# Resolve target directory
$targetDir = if ([System.IO.Path]::IsPathRooted($OutDir)) {
    $OutDir
} else {
    Join-Path $rootDir $OutDir
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  MonsterHotel Windows Standalone Packaging Routine" -ForegroundColor Cyan
Write-Host "  Target: $targetDir" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Clean destination if requested
if ($Clean -and (Test-Path $targetDir)) {
    Write-Host "[1/6] Cleaning existing output directory: $targetDir..." -ForegroundColor Yellow
    Remove-Item -Path $targetDir -Recurse -Force
}

if (-not (Test-Path $targetDir)) {
    Write-Host "[1/6] Creating target directory: $targetDir..." -ForegroundColor Green
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
} else {
    Write-Host "[1/6] Target directory ready: $targetDir" -ForegroundColor Green
}

# 2. Locate, freshness-check and copy MonsterHotel.exe
Write-Host "[2/6] Locating MonsterHotel.exe and checking freshness..." -ForegroundColor Yellow

$sourceExe = Join-Path $rootDir "out\MonsterHotel.exe"
$destExe = Join-Path $targetDir "MonsterHotel.exe"

$sourceItem = if (Test-Path -LiteralPath $sourceExe) { Get-Item -LiteralPath $sourceExe } else { $null }

if (-not $sourceItem) {
    if ($SkipBuild) {
        Write-Error "out\MonsterHotel.exe not found and -SkipBuild was supplied. Build it first: powershell -NoProfile -File scripts\BuildWindows.ps1 -NoLaunch"
        exit 1
    }
    Write-Host "  out\MonsterHotel.exe not found. Building it..." -ForegroundColor Yellow
    Invoke-FreshBuild
    if (-not (Test-Path -LiteralPath $sourceExe)) {
        Write-Error "BuildWindows.ps1 completed but $sourceExe is still missing."
        exit 1
    }
    $sourceItem = Get-Item -LiteralPath $sourceExe
}

# Always verify the *source* exe, never the destination copy. A destination
# timestamp only proves a copy happened; the PE stamp proves the linker ran.
$mainCFile = Join-Path $rootDir "out\c\main.c"
$freshness = Get-ExeFreshness -ExePath $sourceExe -MainCPath $mainCFile

if (-not $freshness.IsFresh) {
    if ($SkipBuild) {
        Write-Error "Stale source exe: $sourceExe - $($freshness.Reason). -SkipBuild was supplied, so packaging aborts. Rebuild with: powershell -NoProfile -ExecutionPolicy Bypass -File scripts\BuildWindows.ps1 -NoLaunch"
        exit 1
    }

    Write-Warning "Stale source exe: $sourceExe - $($freshness.Reason). Rebuilding before packaging..."
    Invoke-FreshBuild
    if (-not (Test-Path -LiteralPath $sourceExe)) {
        Write-Error "BuildWindows.ps1 completed but $sourceExe is still missing."
        exit 1
    }
    $sourceItem = Get-Item -LiteralPath $sourceExe
    $freshness = Get-ExeFreshness -ExePath $sourceExe -MainCPath $mainCFile
    if (-not $freshness.IsFresh) {
        Write-Error "Source exe is still stale after rebuild: $($freshness.Reason). Check that Haxe regenerated out\c\main.c and GCC relinked out\MonsterHotel.exe."
        exit 1
    }
}

$peText = if ($freshness.PeTimestamp) { $freshness.PeTimestamp.ToString('yyyy-MM-dd HH:mm:ss') + ' UTC' } else { 'unknown' }
Write-Host "  [OK] Source exe fresh ($($freshness.Reason)); PE timestamp $peText" -ForegroundColor Green
Write-Host "  Source: $sourceExe ($($sourceItem.Length) B, file time $($sourceItem.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')))" -ForegroundColor Gray

Copy-Item -Path $sourceExe -Destination $destExe -Force

$copiedItem = Get-Item -LiteralPath $destExe
if ($copiedItem.Length -ne $sourceItem.Length) {
    Write-Error "Copy verification failed: $destExe is $($copiedItem.Length) B but source is $($sourceItem.Length) B."
    exit 1
}
Write-Host "  [OK] MonsterHotel.exe ready ($([Math]::Round($copiedItem.Length / 1MB, 2)) MB, $($copiedItem.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')))" -ForegroundColor Green

# 3. Copy HashLink native runtime libraries (DLLs & HDLLs)
Write-Host "[3/6] Copying native runtime libraries from .tools/hashlink..." -ForegroundColor Yellow
$hlDir = Join-Path $rootDir ".tools\hashlink"
if (-not (Test-Path $hlDir)) {
    Write-Error "HashLink runtime tools directory not found at $hlDir"
    exit 1
}

# Loader-required hlsdl set: the exe imports libhl + these six hdlls; sdl.hdll
# loads SDL3.dll, openal.hdll loads OpenAL32.dll, vcruntime140 backs the
# MinGW/UCRT runtime. No DirectX/dxcompiler/dxil runtime is shipped.
$runtimeFiles = @(
    "libhl.dll",
    "sdl.hdll",
    "SDL3.dll",
    "openal.hdll",
    "OpenAL32.dll",
    "fmt.hdll",
    "ui.hdll",
    "uv.hdll",
    "vcruntime140.dll"
)

# heaps.hdll is deliberately NOT shipped: it is JIT-dev-only for
# `hl out/dev/MonsterHotel.hl` and is never imported by the HL/C executable.

$missingLibs = @()
$copiedLibs = 0
foreach ($file in $runtimeFiles) {
    $srcPath = Join-Path $hlDir $file
    if (-not (Test-Path -LiteralPath $srcPath)) {
        $missingLibs += $file
        continue
    }
    Copy-Item -Path $srcPath -Destination (Join-Path $targetDir $file) -Force
    $copiedLibs++
}

if ($missingLibs.Count -gt 0) {
    Write-Error "Missing required runtime libraries in ${hlDir}: $($missingLibs -join ', ')"
    exit 1
}
Write-Host "  [OK] Copied $copiedLibs runtime libraries (*.dll, *.hdll)" -ForegroundColor Green

# 4. Mirror asset package (res/) excluding the generated .tmp cache
Write-Host "[4/6] Mirroring game assets (res/)..." -ForegroundColor Yellow
$srcResDir = Join-Path $rootDir "res"
$dstResDir = Join-Path $targetDir "res"

if (-not (Test-Path $srcResDir)) {
    Write-Error "Asset directory not found at $srcResDir"
    exit 1
}

if (Test-Path $dstResDir) {
    Remove-Item -Path $dstResDir -Recurse -Force
}
New-Item -ItemType Directory -Path $dstResDir -Force | Out-Null

Get-ChildItem -Path $srcResDir -Force |
    Where-Object { $_.Name -ne ".tmp" } |
    ForEach-Object { Copy-Item -Path $_.FullName -Destination $dstResDir -Recurse -Force }

# Belt-and-braces: drop any nested .tmp caches that slipped in with a directory.
Get-ChildItem -Path $dstResDir -Recurse -Force -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -eq ".tmp" } |
    Remove-Item -Recurse -Force

$copiedAssetFiles = (Get-ChildItem -Path $dstResDir -Recurse -File).Count
Write-Host "  [OK] Mirrored $copiedAssetFiles asset files into $dstResDir" -ForegroundColor Green

if (-not (Test-Path (Join-Path $dstResDir "manifest.json"))) {
    Write-Error "res\manifest.json was not copied into the package."
    exit 1
}

# 5. Verify Package Integrity and Self-Containment
Write-Host "[5/6] Verifying package integrity & self-containment..." -ForegroundColor Yellow

$missingMandatory = @()
$mandatoryFiles = @(
    "MonsterHotel.exe",
    "libhl.dll",
    "sdl.hdll",
    "SDL3.dll",
    "openal.hdll",
    "OpenAL32.dll",
    "fmt.hdll",
    "ui.hdll",
    "uv.hdll",
    "vcruntime140.dll",
    "res\manifest.json",
    "res\data\data.cdb"
)

foreach ($m in $mandatoryFiles) {
    $checkPath = Join-Path $targetDir $m
    if (-not (Test-Path $checkPath)) {
        $missingMandatory += $m
    }
}

if ($missingMandatory.Count -gt 0) {
    Write-Error "Package is incomplete! Missing mandatory files: $($missingMandatory -join ', ')"
    exit 1
}

# Calculate statistics
$allPackagedFiles = Get-ChildItem -Path $targetDir -Recurse -File
$totalSize = ($allPackagedFiles | Measure-Object -Property Length -Sum).Sum
Write-Host "  [OK] Verification passed:" -ForegroundColor Green
Write-Host "       Total packaged files: $($allPackagedFiles.Count)" -ForegroundColor Gray
Write-Host "       Total package size:   $([Math]::Round($totalSize / 1MB, 2)) MB" -ForegroundColor Gray
Write-Host "       Self-contained:       YES (SDL3/sdl.hdll + OpenAL & assets bundled)" -ForegroundColor Gray

# Detect the compiled renderer driver from the HLC symbol table. Recording the
# actual engine driver (not a guess) makes it obvious whether a package is the
# SDL/GL (hlsdl) build or a stale DirectX (hldx) build.
$exeBytes = [System.IO.File]::ReadAllBytes($destExe)
$exeAscii = [System.Text.Encoding]::ASCII.GetString($exeBytes)
# HLC stores some Boot literals as UTF-16, so the auto_exit probe scans both.
$exeWide = [System.Text.Encoding]::Unicode.GetString($exeBytes)
$engineDriver = if ($exeAscii.Contains("GlDriver") -and -not $exeAscii.Contains("DirectXDriver")) {
    "hlsdl (h3d.impl.GlDriver)"
} elseif ($exeAscii.Contains("DirectXDriver")) {
    "hldx (h3d.impl.DirectXDriver) - STALE, rebuild with build-hlc-windows.hxml"
} else {
    "unknown (no GlDriver symbol found)"
}

# Write a human-readable package manifest (res\manifest.json is the game asset manifest).
$manifestPath = Join-Path $targetDir "PACKAGE-MANIFEST.txt"
$manifestLines = @(
    "MonsterHotel - Windows x64 SDL/OpenGL (hlsdl) package",
    "Generated:        $([DateTime]::Now.ToString('yyyy-MM-dd HH:mm:ss'))",
    "Launcher:         MonsterHotel.exe",
    "Engine driver:    $engineDriver",
    "Source exe:       out\MonsterHotel.exe",
    "Source PE time:   $peText",
    "Source timestamp: $($sourceItem.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))",
    "Source size:      $($sourceItem.Length) bytes",
    "Exe SHA256:       $((Get-FileHash -Path $destExe -Algorithm SHA256).Hash)",
    "Assets:           res\ ($copiedAssetFiles files, .tmp cache excluded)",
    "Runtime DLLs/HDLLs (loader-required):"
)
foreach ($file in $runtimeFiles) {
    $filePath = Join-Path $targetDir $file
    $manifestLines += "  $file  $((Get-FileHash -Path $filePath -Algorithm SHA256).Hash)"
}
$manifestLines += @(
    "",
    "Launch:",
    "  .\MonsterHotel.exe",
    "",
    "Diagnostics:",
    "  Exe must contain HLC symbol 'showGame_failed_' (SceneRouter error marker).",
    "  PE imports must include sdl.hdll, libhl.dll, fmt.hdll, openal.hdll, ui.hdll, uv.hdll.",
    "  Release uses GCC -O1: GCC 16.2.0 miscompiles HL/C at -O2/-O3 (black screen).",
    "  Remove .tmp anywhere under res\ to force a clean asset cache rebuild.",
    "",
    "Rebuild + package + run (one command):",
    "  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\PackageWindows.ps1 -Clean -Run",
    "",
    "Automated launch test (sanitized PATH, boot to Title):",
    "  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\PackageWindows.ps1 -OutDir dist-gl -Clean -TestRun"
)
Set-Content -Path $manifestPath -Value $manifestLines -Encoding UTF8
Write-Host "  [OK] Wrote package manifest: $manifestPath" -ForegroundColor Green

# 6. Optional TestRun: launch executable in clean environment
if ($TestRun) {
    Write-Host "[6/6] Executing standalone launch test (clean environment)..." -ForegroundColor Yellow

    # auto_exit is a compile-time define, not a runtime argument. HLC mangles the
    # literal "[Boot] Auto exit reached after 60 frames." to Auto_exit_reached in
    # the binary, so its presence proves this exe can terminate by itself.
    $hasCompileTimeAutoExit = $exeAscii.Contains("Auto_exit_reached") -or
                              $exeAscii.Contains("Auto exit reached") -or
                              $exeWide.Contains("Auto exit reached") -or
                              $exeWide.Contains("Auto_exit_reached")

    if (-not $hasCompileTimeAutoExit) {
        Write-Host "  No compile-time auto_exit marker: running a boot smoke test instead (expects the Title scene log, then stops the process)." -ForegroundColor Gray
    }

    # Create a sanitized PATH without any dev tools
    $pathParts = $env:PATH -split ';' | Where-Object {
        $_ -and
        $_ -notmatch '\\\.tools' -and
        $_ -notmatch '\\haxe' -and
        $_ -notmatch '\\neko' -and
        $_ -notmatch '\\hashlink' -and
        $_ -notmatch '\\gcc' -and
        $_ -notmatch '\\mingw'
    }
    $cleanPath = $pathParts -join ';'

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $destExe
    $startInfo.WorkingDirectory = $targetDir
    $startInfo.Arguments = ""
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.CreateNoWindow = $true

    # Set sanitized environment
    $startInfo.EnvironmentVariables["PATH"] = $cleanPath
    $startInfo.EnvironmentVariables.Remove("HAXEPATH")
    $startInfo.EnvironmentVariables.Remove("NEKOPATH")
    $startInfo.EnvironmentVariables.Remove("HAXE_STD_PATH")
    $startInfo.EnvironmentVariables.Remove("HASHLINK")

    $mode = if ($hasCompileTimeAutoExit) { "compile-time auto_exit" } else { "boot smoke (Title scene)" }
    Write-Host "  Starting $destExe with sanitized PATH ($mode)..." -ForegroundColor Gray
    $proc = [System.Diagnostics.Process]::Start($startInfo)

    $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
    $stderrTask = $proc.StandardError.ReadToEndAsync()

    $exitedInTime = $proc.WaitForExit($TimeoutSeconds * 1000)
    $killed = $false
    if (-not $exitedInTime) {
        Write-Host "  Process still running after $TimeoutSeconds s. Stopping process..." -ForegroundColor Gray
        $proc.Kill()
        $proc.WaitForExit(2000) | Out-Null
        $killed = $true
    }

    $stdout = $stdoutTask.Result
    $stderr = $stderrTask.Result

    if ($stdout) {
        Write-Host "  [STDOUT] $stdout" -ForegroundColor DarkGray
    }
    if ($stderr) {
        Write-Host "  [STDERR] $stderr" -ForegroundColor DarkYellow
    }

    $sawTitle = $stdout -match [regex]::Escape("[Boot] Title scene displayed successfully.")
    $sawGlDriver = $stdout -match "h3d\.impl\.GlDriver"
    $sawRenderFailure = $stdout -match [regex]::Escape("render() FAILED") -or
                        $stdout -match [regex]::Escape("showGame failed")

    if ($hasCompileTimeAutoExit) {
        if (-not $exitedInTime) {
            Write-Error "Standalone launch test FAILED: process did not exit within $TimeoutSeconds s despite auto_exit."
            exit 1
        }
        if ($proc.ExitCode -ne 0) {
            Write-Error "Standalone launch test FAILED with exit code $($proc.ExitCode)."
            exit 1
        }
        if (-not $sawTitle -or $sawRenderFailure) {
            Write-Error "Standalone launch test FAILED: the exe exited without reaching the Title scene cleanly."
            exit 1
        }
        Write-Host "  Process exited with code 0." -ForegroundColor Gray
        Write-Host "  [OK] Standalone execution test passed successfully!" -ForegroundColor Green
    } else {
        if ($sawRenderFailure) {
            Write-Error "Boot smoke test FAILED: the exe logged a render/scene failure."
            exit 1
        }
        if (-not $killed -and $proc.ExitCode -ne 0) {
            Write-Error "Boot smoke test FAILED: the exe exited with code $($proc.ExitCode) before the check completed."
            exit 1
        }
        if (-not $sawTitle -or -not $sawGlDriver) {
            Write-Error "Boot smoke test FAILED: no successful '[Boot] Title scene displayed successfully.' + GlDriver log within $TimeoutSeconds s (sanitized PATH)."
            exit 1
        }
        Write-Host "  [OK] Boot smoke passed: Title scene reached on h3d.impl.GlDriver with a sanitized PATH." -ForegroundColor Green
    }

    # Booting the packaged exe rebuilds the res\.tmp asset cache next to the exe.
    # That cache is generated state, not part of the distribution: strip it (and
    # any save file written by the test) so dist stays exactly what was verified.
    Get-ChildItem -Path $targetDir -Recurse -Force -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq ".tmp" } |
        Remove-Item -Recurse -Force
    $testSave = Join-Path $targetDir "cm2.sav"
    if (Test-Path -LiteralPath $testSave) {
        Remove-Item -LiteralPath $testSave -Force
    }
    Write-Host "  [OK] Removed launch-test cache/save state (res\.tmp, cm2.sav)." -ForegroundColor Gray
} else {
    Write-Host "[6/6] Packaging complete. Use -TestRun for an auto-exit smoke test or -Run to launch the game." -ForegroundColor Green
}

# 7. Optional interactive launch of the packaged distribution.
if ($Run) {
    Write-Host "[7/7] Launching packaged game: $destExe" -ForegroundColor Yellow
    Push-Location $targetDir
    try {
        & $destExe
        $runExit = $LASTEXITCODE
    }
    finally {
        Pop-Location
    }
    if ($null -ne $runExit -and $runExit -ne 0) {
        Write-Warning "Game exited with code $runExit."
    }
}

Write-Host "==========================================================" -ForegroundColor Green
Write-Host "  PACKAGING SUCCESSFUL: $targetDir" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
exit 0
