param(
    [Parameter(Mandatory = $true)]
    [string[]]$Files
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir

$forbiddenPatterns = @(
    '\bimport\s+flash\.',
    '\bimport\s+openfl\.',
    '\bimport\s+lime\.',
    '\bimport\s+mt\.flash\.',
    '\bimport\s+mtnative\.',
    '\bTODO_PORT\b',
    '\bFIXME_PORT\b'
)

$failed = $false

foreach ($relPath in $Files) {
    $fullPath = if ([System.IO.Path]::IsPathRooted($relPath)) { $relPath } else { Join-Path $rootDir $relPath }
    if (-not (Test-Path $fullPath)) {
        Write-Error "File not found: $relPath ($fullPath)"
        $failed = $true
        continue
    }

    $lines = Get-Content $fullPath
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        # Ignore comments
        $trimmed = $line.Trim()
        if ($trimmed.StartsWith("//") -or $trimmed.StartsWith("*")) {
            continue
        }
        foreach ($pat in $forbiddenPatterns) {
            if ($line -match $pat) {
                Write-Host "Violation in $relPath (line $($i+1)): $line (matched $pat)" -ForegroundColor Red
                $failed = $true
            }
        }
    }
}

if ($failed) {
    Write-Host "CheckPort found violations." -ForegroundColor Red
    exit 1
}

Write-Host "CheckPort: All specified files passed port checks." -ForegroundColor Green
exit 0
