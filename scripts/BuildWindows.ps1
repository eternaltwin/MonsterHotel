param(
    [ValidateSet("Release", "Debug")]
    [string]$Configuration = "Release",
    [switch]$AutoExit,
    # -NoRun is the legacy name; -NoLaunch is the explicit packaging switch.
    [switch]$NoRun,
    [switch]$NoLaunch,
    [switch]$Clean,
    [string]$OutDir = "$PSScriptRoot\..\out"
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = (Resolve-Path "$scriptDir\..").Path
. "$scriptDir\InitEnv.ps1"

Write-Host "=== MonsterHotel Windows Native Build ($Configuration) ===" -ForegroundColor Cyan

# 1. Verification of toolchain
powershell -NoProfile -File "$scriptDir\CheckToolchain.ps1" -Target Windows
if ($LASTEXITCODE -ne 0) {
    Write-Error "Toolchain check failed!"
    exit 1
}

$cDir = "$rootDir\out\c"
$outExeDir = (Resolve-Path -Path $OutDir -ErrorAction SilentlyContinue)
if (-not $outExeDir) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
    $outExeDir = (Resolve-Path -Path $OutDir).Path
} else {
    $outExeDir = $outExeDir.Path
}

$outExe = "$outExeDir\MonsterHotel.exe"

# 2. Clean if requested
if ($Clean) {
    Write-Host "Cleaning build output..."
    if (Test-Path $cDir) {
        Remove-Item -Path $cDir -Recurse -Force
    }
    if (Test-Path $outExe) {
        Remove-Item -Path $outExe -Force
    }
}

# 3. Generate HL/C source with Haxe
$haxeArgs = @("build-hlc-windows.hxml")
if ($AutoExit) {
    $haxeArgs += "-D"
    $haxeArgs += "auto_exit"
}

Write-Host "Generating HL/C C sources via Haxe ($($haxeArgs -join ' '))..."
Push-Location $rootDir
try {
    & haxe $haxeArgs
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Haxe HL/C source generation failed!"
        exit 1
    }
}
finally {
    Pop-Location
}

if (-not (Test-Path "$cDir\main.c")) {
    Write-Error "Generated source not found at $cDir\main.c!"
    exit 1
}

# 4. Stop any running instance before touching runtime DLLs.
# A launched MonsterHotel.exe keeps libhl.dll/*.hdll mapped, so Copy-Item fails
# with a sharing violation and leaves a half-updated runtime. Killing it here is
# what makes the DLL/res steps safely repeatable; the warning makes the side
# effect explicit.
$runningGame = @(Get-Process -Name "MonsterHotel" -ErrorAction SilentlyContinue)
if ($runningGame.Count -gt 0) {
    Write-Warning "MonsterHotel.exe is running (PID: $($runningGame.Id -join ', ')). Stopping it so runtime DLLs and res/ can be replaced."
    & taskkill.exe /IM MonsterHotel.exe /F /T 2>&1 | Out-Null
    Start-Sleep -Milliseconds 500
    $stillRunning = @(Get-Process -Name "MonsterHotel" -ErrorAction SilentlyContinue)
    if ($stillRunning.Count -gt 0) {
        Write-Error "Could not stop MonsterHotel.exe (PID: $($stillRunning.Id -join ', ')). Close it and re-run."
        exit 1
    }
    Write-Host "  [OK] Running instance stopped." -ForegroundColor Green
}

# 5. Copy runtime DLLs / HDLLs to output directory
$hlDir = "$rootDir\.tools\hashlink"
# Loader-required SDL/OpenGL (hlsdl) runtime set. MonsterHotel.exe imports
# libhl.dll, sdl.hdll, fmt.hdll, openal.hdll, ui.hdll and uv.hdll; sdl.hdll loads
# SDL3.dll, openal.hdll loads OpenAL32.dll, and vcruntime140.dll backs the CRT.
# No dxcompiler/dxil/DirectX runtime is required on the GL path.
$runtimeDlls = @(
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

# heaps.hdll is only needed by the JIT dev build (`hl out/dev/MonsterHotel.hl`);
# the HL/C executable does not import it, so it is copied when present but is
# never a hard requirement for the native build.
$optionalRuntimeDlls = @(
    "heaps.hdll"
)

$missingDlls = @()
$copiedDlls = 0
$currentDlls = 0
foreach ($dll in $runtimeDlls) {
    $src = "$hlDir\$dll"
    if (-not (Test-Path $src)) {
        $missingDlls += $dll
        continue
    }
    $dst = "$outExeDir\$dll"
    # Idempotent copy: skip when destination is byte-identical, so re-running the
    # build never rewrites (or locks) an unchanged runtime library.
    $same = $false
    if (Test-Path $dst) {
        $srcItem = Get-Item -LiteralPath $src
        $dstItem = Get-Item -LiteralPath $dst
        if ($srcItem.Length -eq $dstItem.Length) {
            $same = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq
                    (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
        }
    }
    if ($same) {
        $currentDlls++
        continue
    }
    # A stale hdll/dll next to the exe is a silent ABI mismatch: refresh it.
    Copy-Item -Path $src -Destination $dst -Force
    $copiedDlls++
}

foreach ($dll in $optionalRuntimeDlls) {
    $src = "$hlDir\$dll"
    if (-not (Test-Path $src)) {
        Write-Warning "Optional dev runtime library not present in ${hlDir}: $dll (only needed to run out\dev\*.hl)"
        continue
    }
    $dst = "$outExeDir\$dll"
    $same = $false
    if (Test-Path $dst) {
        $srcItem = Get-Item -LiteralPath $src
        $dstItem = Get-Item -LiteralPath $dst
        if ($srcItem.Length -eq $dstItem.Length) {
            $same = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq
                    (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
        }
    }
    if ($same) {
        $currentDlls++
        continue
    }
    Copy-Item -Path $src -Destination $dst -Force
    $copiedDlls++
}

if ($missingDlls.Count -gt 0) {
    Write-Error "Missing required runtime libraries in ${hlDir}: $($missingDlls -join ', ')"
    exit 1
}
Write-Host "  [OK] Runtime libraries ready ($copiedDlls refreshed, $currentDlls already current)" -ForegroundColor Green

# Mirror res/ so renamed/removed assets never linger from a previous build.
# robocopy /MIR is idempotent: unchanged files are skipped, only extraneous
# destination files are deleted. .tmp is a generated runtime cache, never shipped.
$srcRes = "$rootDir\res"
$dstRes = "$outExeDir\res"
if (-not (Test-Path $srcRes)) {
    Write-Error "Asset directory not found at $srcRes!"
    exit 1
}

if ($srcRes -ne $dstRes) {
    Write-Host "Mirroring res/ to $dstRes (robocopy /MIR, .tmp excluded)..."
    $robocopyArgs = @(
        $srcRes, $dstRes,
        "/MIR", "/XD", ".tmp",
        "/R:2", "/W:1",
        "/NFL", "/NDL", "/NJH", "/NJS", "/NP"
    )
    & robocopy.exe @robocopyArgs | Out-Host
    $robocopyExit = $LASTEXITCODE
    # robocopy uses 0-7 as success/informational; >=8 is a real failure.
    if ($robocopyExit -ge 8) {
        Write-Error "Asset mirror failed: robocopy exited with code $robocopyExit."
        exit 1
    }
    # /XD prevents .tmp from being copied but would leave a pre-existing cache in
    # the destination; delete it so a mirror is always a clean, shippable tree.
    Get-ChildItem -Path $dstRes -Recurse -Force -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq ".tmp" } |
        Remove-Item -Recurse -Force
    $mirroredCount = (Get-ChildItem -Path $dstRes -Recurse -File).Count
    Write-Host "  [OK] Mirrored $mirroredCount asset files into $dstRes" -ForegroundColor Green
}

# 6. Compile with GCC
# GCC 16.2.0 (MinGW-w64 UCRT) miscompiles HashLink HLC output at -O2/-O3: the exe
# starts, GlDriver reports no GL error and issues draw calls, but every frame reads
# back fully black. Verified with an in-app glReadPixels dump of the real title
# scene: -O1/-Og/-Os = 100% non-black pixels, -O2/-O3 = 0%. Keep Release at -O1
# until the toolchain is replaced; do NOT raise this to -O2.
$optFlag = if ($Configuration -eq "Release") { "-O1" } else { "-O0" }
$hlInclude = "$hlDir\include"

Write-Host "Compiling native binary with GCC ($optFlag -std=c11)..."
$gccArgs = @(
    $optFlag,
    "-std=c11",
    "-I", $cDir,
    "-I", $hlInclude,
    "$cDir\main.c",
    "-L", $hlDir,
    "-lhl",
    "-lsdl",
    "-lopenal",
    "-lfmt",
    "-lui",
    "-luv",
    "-ldbghelp",
    "-municode",
    "-o", $outExe
)

Write-Host "gcc $($gccArgs -join ' ')"
Push-Location $rootDir
try {
    & gcc $gccArgs
    if ($LASTEXITCODE -ne 0) {
        Write-Error "GCC compilation failed!"
        exit 1
    }
}
finally {
    Pop-Location
}

if (-not (Test-Path $outExe)) {
    Write-Error "Binary was not produced at $outExe!"
    exit 1
}

$exeSize = (Get-Item $outExe).Length
Write-Host "Successfully built: $outExe ($([math]::Round($exeSize / 1MB, 2)) MB)" -ForegroundColor Green

# 7. Execute unless suppressed. PackageWindows always passes -NoLaunch (and
# -NoRun for backwards compatibility) so packaging never leaves a game running
# that would lock the next package copy.
if (-not $NoRun -and -not $NoLaunch) {
    Write-Host "Launching $outExe..."
    Push-Location $rootDir
    try {
        & $outExe
    }
    finally {
        Pop-Location
    }
}

exit 0
