param()
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Split-Path -Parent $PSScriptRoot)).Path
Set-Location -LiteralPath $root

function Get-ReleaseEntries([string]$Directory, [string]$Base = $Directory) {
    foreach ($entry in Get-ChildItem -LiteralPath $Directory -Force) {
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "A release directory cannot contain a link: $($entry.FullName)"
        }
        $entry.FullName.Substring($Base.Length + 1).Replace('\', '/')
        if ($entry.PSIsContainer) { Get-ReleaseEntries $entry.FullName $Base }
    }
}

$out = Join-Path $root 'out'
New-Item -ItemType Directory -Path $out -Force | Out-Null
foreach ($path in @($out, (Join-Path $root 'public'), (Join-Path $root 'dist'))) {
    if (Test-Path -LiteralPath $path) {
        $item = Get-Item -LiteralPath $path -Force
        if (!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Expected an ordinary directory at $path"
        }
    }
}

$lock = [IO.File]::Open((Join-Path $out 'release.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
$stage = Join-Path $out ('release-' + [guid]::NewGuid().ToString('N'))
$public = Join-Path $stage 'public'
$dist = Join-Path $stage 'dist'
$backup = Join-Path $stage 'previous'
$saved = @()
$published = @()
$cleanup = $true
try {
    $manifestName = '.monster-hotel-release.json'
    $existing = @{}
    foreach ($name in 'public','dist') {
        $path = Join-Path $root $name
        if (Test-Path -LiteralPath $path) { $existing[$name] = @(Get-ReleaseEntries $path) }
    }
    if ($existing.Count) {
        $manifestPath = Join-Path $root "dist/$manifestName"
        if (!(Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
            throw 'Move the existing public/ and dist/ directories before building a new release.'
        }
        $previous = Get-Content -LiteralPath $manifestPath -Encoding UTF8 -Raw | ConvertFrom-Json
        foreach ($name in $existing.Keys) {
            foreach ($entry in $existing[$name]) {
                if ($entry -cnotin $previous.$name) {
                    throw "Move the untracked release entry $name/$entry before rebuilding."
                }
            }
        }
    }

    & "$PSScriptRoot/BuildWeb.ps1" -OutDir $public -ToolsDir (Join-Path $stage 'tools')
    & "$PSScriptRoot/BuildServer.ps1" -OutDir $dist
    Copy-Item -LiteralPath 'backend/main.mjs','backend/migrate.mjs','backend/migrations.mjs','backend/repository.mjs','backend/server.mjs','backend/version.mjs','res/data/data.cdb' -Destination $dist
    $migrations = New-Item -ItemType Directory -Path (Join-Path $dist 'db')
    Copy-Item -Path 'db/*.sql' -Destination $migrations.FullName
    @{
        public = @(Get-ReleaseEntries $public)
        dist = @((Get-ReleaseEntries $dist)) + $manifestName
    } | ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $dist $manifestName) -Encoding UTF8
    New-Item -ItemType Directory -Path $backup | Out-Null

    try {
        foreach ($name in 'public','dist') {
            $destination = Join-Path $root $name
            if (Test-Path -LiteralPath $destination) {
                Move-Item -LiteralPath $destination -Destination (Join-Path $backup $name)
                $saved += $name
            }
            Move-Item -LiteralPath (Join-Path $stage $name) -Destination $destination
            $published += $name
        }
    } catch {
        $cleanup = $false
        foreach ($name in $published) {
            Move-Item -LiteralPath (Join-Path $root $name) -Destination (Join-Path $stage $name)
        }
        foreach ($name in $saved) {
            Move-Item -LiteralPath (Join-Path $backup $name) -Destination (Join-Path $root $name)
        }
        $cleanup = $true
        throw
    }
    Write-Output 'Release assembled in public/ and dist/.'
} finally {
    try {
        if ($cleanup -and (Test-Path -LiteralPath $stage)) {
            Remove-Item -LiteralPath $stage -Recurse -Force
        }
    } finally {
        $lock.Dispose()
    }
}
