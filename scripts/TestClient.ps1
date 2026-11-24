param([int]$TimeoutSeconds = 90, [string]$OutputDirectory = 'out/client-regression',
    [ValidateSet('ClientRegression','GameplayRegression','StartupFailure')][string]$TestMain = 'ClientRegression')
$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectDir
. (Join-Path $PSScriptRoot 'InitEnv.ps1')
$outputPath = [IO.Path]::GetFullPath((Join-Path $projectDir $OutputDirectory))
$outRoot = [IO.Path]::GetFullPath((Join-Path $projectDir 'out')) + [IO.Path]::DirectorySeparatorChar
if (-not $outputPath.StartsWith($outRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Test output must stay below out/' }
New-Item -ItemType Directory -Path $outputPath -Force | Out-Null
robocopy (Join-Path $projectDir 'res') (Join-Path $outputPath 'res') /E /XD .tmp /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -gt 7) { throw 'Resource copy failed' }
$originalSaveHash = (Get-FileHash -LiteralPath (Join-Path $projectDir 'cm2.sav') -Algorithm SHA256).Hash
$target = Join-Path $outputPath "$TestMain.hl"
haxe build-windows-base.hxml -main "tests.visual.$TestMain" -D disableTutorial -D "resourcesPath=$outputPath/res" -hl $target
if ($LASTEXITCODE -ne 0) { throw 'Client regression compilation failed' }
$stdout = Join-Path $outputPath 'stdout.txt'
$stderr = Join-Path $outputPath 'stderr.txt'
$run = Start-Process -FilePath (Join-Path $projectDir '.tools/hashlink/hl.exe') -ArgumentList @($target) -WorkingDirectory $outputPath -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
$null = $run.Handle
try {
    if (-not $run.WaitForExit($TimeoutSeconds * 1000)) { throw 'Client regression timed out' }
    $run.WaitForExit()
    Get-Content -LiteralPath $stdout -Encoding UTF8
    Get-Content -LiteralPath $stderr -Encoding UTF8
    if ($run.ExitCode -ne 0) { throw "Client regression failed: $($run.ExitCode)" }
    $marker = @{ClientRegression='CLIENT REGRESSION';GameplayRegression='GAMEPLAY REGRESSION';StartupFailure='STARTUP FAILURE'}[$TestMain]
    if (-not (Select-String -LiteralPath $stdout -SimpleMatch "$marker COMPLETE failures=0" -Quiet)) { throw 'Client regression incomplete' }
} finally {
    if (-not $run.HasExited) { Stop-Process -Id $run.Id -Force }
    if ((Get-FileHash -LiteralPath (Join-Path $projectDir 'cm2.sav') -Algorithm SHA256).Hash -ne $originalSaveHash) { throw 'Original player save changed' }
}
