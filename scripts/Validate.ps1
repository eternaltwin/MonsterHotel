param(
    [ValidateSet("M0", "M1", "M2", "M3", "M4", "M5")]
    [string]$Milestone = "M0"
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir
. "$scriptDir\InitEnv.ps1"

Write-Host "=== Validating Milestone $Milestone ===" -ForegroundColor Cyan

switch ($Milestone) {
    "M0" {
        # 1. Toolchain
        Write-Host "Gate 1: Toolchain check..."
        powershell -NoProfile -File "$scriptDir\CheckToolchain.ps1" -Target HL
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 2. MT Sources Cache
        Write-Host "Gate 2: MT Sources check..."
        powershell -NoProfile -File "$scriptDir\FetchMtSources.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 3. Static checks on src
        Write-Host "Gate 3: CheckPort on ported files..."
        $filesToCheck = @(
            "src/compat/mt/MLib.hx",
            "src/compat/mt/Rand.hx",
            "src/compat/mt/RandList.hx",
            "src/compat/mt/Utf8.hx",
            "src/compat/mt/deepnight/Color.hx",
            "src/compat/mt/deepnight/Lib.hx",
            "src/common/Data.hx",
            "src/common/com/Protocol.hx",
            "src/common/com/GameData.hx",
            "src/common/com/SHotel.hx",
            "src/common/com/SRoom.hx",
            "src/common/com/SClient.hx",
            "src/common/com/Solver.hx",
            "src/app/Boot.hx",
            "src/compat/mh/core/FixedClock.hx"
        )
        & "$scriptDir\CheckPort.ps1" -Files $filesToCheck
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 4. Unit tests
        Write-Host "Gate 4: Unit tests..."
        $tests = @(
            "tests.MathRandomTest",
            "tests.CollectionsUnicodeTest",
            "tests.PureHelpersTest",
            "tests.ProtocolTest",
            "tests.DataSmoke",
            "tests.SolverTest",
            "tests.FixedClockTest"
        )
        foreach ($t in $tests) {
            Write-Host " Running $t..."
            haxe build-tests.hxml -main $t
            if ($LASTEXITCODE -ne 0) {
                Write-Error "Test $t failed!"
                exit 1
            }
        }

        # 5. Core smoke
        Write-Host "Gate 5: Core Smoke test (build-core.hxml)..."
        haxe build-core.hxml
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 6. HL Build
        Write-Host "Gate 6: HL Build (build-hl.hxml)..."
        haxe build-hl.hxml
        if ($LASTEXITCODE -ne 0) { exit 1 }

        if (-not (Test-Path "$rootDir\out\dev\MonsterHotel.hl")) {
            Write-Error "MonsterHotel.hl was not produced!"
            exit 1
        }

        Write-Host "=== Milestone M0 VALIDATED SUCCESSFULLY ===" -ForegroundColor Green
        exit 0
    }
    "M1" {
        # 1. Assets verification
        Write-Host "Gate 1: Checking prepared assets..."
        powershell -NoProfile -File "$scriptDir\PrepareAssets.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 2. Fonts verification
        Write-Host "Gate 2: Checking generated BMFonts..."
        powershell -NoProfile -File "$scriptDir\BuildFonts.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 3. Reference captures verification
        Write-Host "Gate 3: Checking visual reference captures registry..."
        powershell -NoProfile -File "$scriptDir\CaptureSmoke.ps1" -CheckOnly
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 4. Static checks on M1 files
        Write-Host "Gate 4: Static code check on M1 ported files..."
        $m1Files = @(
            "src/compat/mh/assets/Atlas.hx",
            "src/compat/mh/assets/AtlasParser.hx",
            "src/compat/mh/assets/PixelMask.hx",
            "src/compat/mh/assets/AssetCatalog.hx",
            "src/compat/mt/data/GetText.hx",
            "src/compat/mh/platform/Locale.hx",
            "src/app/SceneRouter.hx",
            "src/app/TitleScene.hx",
            "src/app/Boot.hx"
        )
        & "$scriptDir\CheckPort.ps1" -Files $m1Files
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 5. Unit tests
        Write-Host "Gate 5: Running M1 unit tests..."
        $m1Tests = @(
            "tests.AtlasTest",
            "tests.LocalizationTest"
        )
        foreach ($t in $m1Tests) {
            Write-Host " Running $t..."
            Push-Location $rootDir
            try {
                haxe build-tests.hxml -main $t
                if ($LASTEXITCODE -ne 0) {
                    Write-Error "Test $t failed!"
                    exit 1
                }
            }
            finally {
                Pop-Location
            }
        }

        # 6. Visual test compilation
        Write-Host "Gate 6: Visual Smoke test compilation..."
        powershell -NoProfile -File "$scriptDir\Visual.ps1" -Main tests.visual.AssetsSmoke -NoRun
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 7. Dev executable build
        Write-Host "Gate 7: HashLink Dev build (build-hl.hxml)..."
        Push-Location $rootDir
        try {
            haxe build-hl.hxml
            if ($LASTEXITCODE -ne 0) { exit 1 }
        }
        finally {
            Pop-Location
        }

        if (-not (Test-Path "$rootDir\out\dev\MonsterHotel.hl")) {
            Write-Error "MonsterHotel.hl was not produced!"
            exit 1
        }

        Write-Host "=== Milestone M1 VALIDATED SUCCESSFULLY ===" -ForegroundColor Green
        exit 0
    }
    "M2" {
        # 1. Assets, Fonts & SoundBank verification
        Write-Host "Gate 1: Checking prepared assets, BMFonts & SoundBank..."
        powershell -NoProfile -File "$scriptDir\PrepareAssets.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        powershell -NoProfile -File "$scriptDir\BuildFonts.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        powershell -NoProfile -File "$scriptDir\BuildSoundBank.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 2. Static checks on M2 files
        Write-Host "Gate 2: Static code check on M2 ported files..."
        $m2Files = @(
            "src/compat/mh/core/Clock.hx",
            "src/compat/mh/core/OfflineSession.hx",
            "src/compat/mh/save/SaveEnvelope.hx",
            "src/compat/mh/save/SaveStore.hx",
            "src/compat/mh/platform/Metrics.hx",
            "src/compat/mh/input/Pointer.hx",
            "src/compat/mh/input/PointerInput.hx",
            "src/compat/mh/audio/AudioMixer.hx",
            "src/compat/mh/audio/Sfx.hx",
            "src/compat/mh/audio/SoundBank.hx"
        )
        & "$scriptDir\CheckPort.ps1" -Files $m2Files
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 3. Unit and Core Parity tests
        Write-Host "Gate 3: Running M2 unit and core parity regression tests..."
        $m2Tests = @(
            "tests.OfflineSessionTest",
            "tests.SaveStoreTest",
            "tests.PointerInputTest",
            "tests.AudioMixerTest",
            "tests.SoundBankTest",
            "tests.CoreParityTest"
        )
        foreach ($t in $m2Tests) {
            Write-Host " Running $t..."
            Push-Location $rootDir
            try {
                haxe build-tests.hxml -main $t
                if ($LASTEXITCODE -ne 0) {
                    Write-Error "Test $t failed!"
                    exit 1
                }
            }
            finally {
                Pop-Location
            }
        }

        # 4. AudioSmoke verification
        Write-Host "Gate 4: AudioSmoke automated verification..."
        Push-Location $rootDir
        try {
            haxe build-visual.hxml -D auto_exit -main tests.visual.AudioSmoke -hl out/tests/tests_visual_AudioSmoke.hl
            if ($LASTEXITCODE -ne 0) { exit 1 }
            hl out/tests/tests_visual_AudioSmoke.hl
            if ($LASTEXITCODE -ne 0) { exit 1 }
        }
        finally {
            Pop-Location
        }

        # 5. CoreGameScene playable slice verification
        Write-Host "Gate 5: CoreGameScene playable slice verification..."
        Push-Location $rootDir
        try {
            haxe build-visual.hxml -D auto_exit -main tests.visual.CoreGameScene -hl out/tests/tests_visual_CoreGameScene.hl
            if ($LASTEXITCODE -ne 0) { exit 1 }
            hl out/tests/tests_visual_CoreGameScene.hl
            if ($LASTEXITCODE -ne 0) { exit 1 }
        }
        finally {
            Pop-Location
        }

        # 6. Dev executable build with port_core
        Write-Host "Gate 6: HashLink Dev build with port_core (build-hl.hxml)..."
        Push-Location $rootDir
        try {
            haxe build-hl.hxml -D port_core
            if ($LASTEXITCODE -ne 0) { exit 1 }
        }
        finally {
            Pop-Location
        }

        if (-not (Test-Path "$rootDir\out\dev\MonsterHotel.hl")) {
            Write-Error "MonsterHotel.hl was not produced!"
            exit 1
        }

        Write-Host "=== Milestone M2 VALIDATED SUCCESSFULLY ===" -ForegroundColor Green
        exit 0
    }
    "M3" {
        # 1. Assets, Fonts & SoundBank verification
        Write-Host "Gate 1: Checking prepared assets, BMFonts & SoundBank..."
        powershell -NoProfile -File "$scriptDir\PrepareAssets.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        powershell -NoProfile -File "$scriptDir\BuildFonts.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        powershell -NoProfile -File "$scriptDir\BuildSoundBank.ps1" -Check
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 2. Static checks on full ported codebase
        Write-Host "Gate 2: Static code check on ported files (verifying zero legacy Flash/OpenFL imports)..."
        $m3Files = @(
            "src/compat/mt/Process.hx",
            "src/compat/mt/Metrics.hx",
            "src/compat/mt/Cooldown.hx",
            "src/compat/mt/Delayer.hx",
            "src/compat/mt/deepnight/Tweenie.hx",
            "src/compat/mt/deepnight/Cinematic.hx",
            "src/compat/mt/deepnight/slb/BLib.hx",
            "src/compat/mt/deepnight/slb/HSprite.hx",
            "src/compat/mt/deepnight/slb/HSpriteBE.hx",
            "src/compat/mh/render/BatchOrder.hx",
            "src/compat/mh/render/CompatBatch.hx",
            "src/client/Main.hx",
            "src/client/Game.hx",
            "src/client/Assets.hx",
            "src/client/SoundMan.hx",
            "src/app/Boot.hx",
            "src/app/SceneRouter.hx"
        )
        & "$scriptDir\CheckPort.ps1" -Files $m3Files
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 3. Comprehensive unit test suite
        Write-Host "Gate 3: Running comprehensive unit test suite..."
        $m3Tests = @(
            "tests.MathRandomTest",
            "tests.CollectionsUnicodeTest",
            "tests.PureHelpersTest",
            "tests.ProtocolTest",
            "tests.DataSmoke",
            "tests.SolverTest",
            "tests.FixedClockTest",
            "tests.AtlasTest",
            "tests.LocalizationTest",
            "tests.OfflineSessionTest",
            "tests.SaveStoreTest",
            "tests.PointerInputTest",
            "tests.AudioMixerTest",
            "tests.SoundBankTest",
            "tests.CoreParityTest",
            "tests.AnimationClockTest",
            "tests.BatchOrderTest",
            "tests.ProcessTest",
            "tests.PlatformServicesTest",
            "tests.GameSessionContractTest"
        )
        foreach ($t in $m3Tests) {
            Write-Host " Running $t..."
            Push-Location $rootDir
            try {
                haxe build-tests.hxml -main $t
                if ($LASTEXITCODE -ne 0) {
                    Write-Error "Test $t failed!"
                    exit 1
                }
            }
            finally {
                Pop-Location
            }
        }

        # 4. HashLink Dev build
        Write-Host "Gate 4: HashLink Dev build (build-hl.hxml)..."
        Push-Location $rootDir
        try {
            haxe build-hl.hxml -D auto_exit
            if ($LASTEXITCODE -ne 0) { exit 1 }
        }
        finally {
            Pop-Location
        }

        if (-not (Test-Path "$rootDir\out\dev\MonsterHotel.hl")) {
            Write-Error "MonsterHotel.hl was not produced!"
            exit 1
        }

        # 5. Automated execution run
        Write-Host "Gate 5: Automated dev build execution with auto_exit..."
        Push-Location $rootDir
        try {
            hl out/dev/MonsterHotel.hl
            if ($LASTEXITCODE -ne 0) {
                Write-Error "Automated hl execution failed!"
                exit 1
            }
        }
        finally {
            Pop-Location
        }

        Write-Host "=== Milestone M3 VALIDATED SUCCESSFULLY ===" -ForegroundColor Green
        exit 0
    }
    "M4" {
        # 1. Toolchain & native environment verification
        Write-Host "Gate 1: Verifying Windows toolchain (Haxe, HashLink, GCC)..."
        powershell -NoProfile -File "$scriptDir\CheckToolchain.ps1" -Target Windows
        if ($LASTEXITCODE -ne 0) { exit 1 }

        # 2. Native Parity and Deterministic Replay test
        Write-Host "Gate 2: Running NativeReplay parity suite..."
        Push-Location $rootDir
        try {
            haxe build-tests.hxml -main tests.NativeReplay
            if ($LASTEXITCODE -ne 0) {
                Write-Error "NativeReplay test failed!"
                exit 1
            }
        }
        finally {
            Pop-Location
        }

        # 3. Native executable compilation
        Write-Host "Gate 3: Verifying native Windows executable build (BuildWindows.ps1)..."
        if (-not (Test-Path "$rootDir\out\MonsterHotel.exe")) {
            powershell -NoProfile -File "$scriptDir\BuildWindows.ps1" -Configuration Release -AutoExit -NoRun
            if ($LASTEXITCODE -ne 0) {
                Write-Error "Native Windows build failed!"
                exit 1
            }
        }
        if (-not (Test-Path "$rootDir\out\MonsterHotel.exe")) {
            Write-Error "out\MonsterHotel.exe was not produced!"
            exit 1
        }
        Write-Host " [OK] Native binary present: out\MonsterHotel.exe" -ForegroundColor Green

        # 4. Packaging and distribution integrity verification
        Write-Host "Gate 4: Packaging standalone Windows distribution (PackageWindows.ps1)..."
        powershell -NoProfile -File "$scriptDir\PackageWindows.ps1" -OutDir "dist-gl" -Clean
        if ($LASTEXITCODE -ne 0) {
            Write-Error "PackageWindows failed!"
            exit 1
        }

        # 5. Automated execution in sanitized environment
        Write-Host "Gate 5: Automated execution test in sanitized standalone environment..."
        powershell -NoProfile -File "$scriptDir\PackageWindows.ps1" -OutDir "dist-gl" -TestRun -TimeoutSeconds 15
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Standalone package execution test failed!"
            exit 1
        }

        Write-Host "=== Milestone M4 VALIDATED SUCCESSFULLY ===" -ForegroundColor Green
        exit 0
    }
    default {
        Write-Error "Validation for milestone $Milestone not yet implemented or pending."
        exit 1
    }
}
