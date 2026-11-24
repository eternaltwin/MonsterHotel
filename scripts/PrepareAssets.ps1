param(
    [switch]$Prepare,
    [switch]$Check
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir

function Get-PngDimensions([string]$filePath) {
    $bytes = [System.IO.File]::ReadAllBytes($filePath)
    if ($bytes.Length -lt 24) { return $null }
    if ($bytes[0] -ne 0x89 -or $bytes[1] -ne 0x50 -or $bytes[2] -ne 0x4E -or $bytes[3] -ne 0x47) {
        return $null
    }
    $w = [System.BitConverter]::ToInt32(@($bytes[19], $bytes[18], $bytes[17], $bytes[16]), 0)
    $h = [System.BitConverter]::ToInt32(@($bytes[23], $bytes[22], $bytes[21], $bytes[20]), 0)
    return @{ Width = $w; Height = $h }
}

$manifestPath = Join-Path $rootDir "res\manifest.json"

# Asset definitions
$atlasList = @(
    @{ Alias = "bgAssets.hd";  BaseName = "bgAssets.hd" },
    @{ Alias = "custo0.hd";    BaseName = "custo0.hd" },
    @{ Alias = "intro";        BaseName = "intro" },
    @{ Alias = "monsters0.hd"; BaseName = "monsters0.hd" },
    @{ Alias = "monsters1.hd"; BaseName = "monsters1.hd" },
    @{ Alias = "monsters2.hd"; BaseName = "monsters2.hd" },
    @{ Alias = "preloader";    BaseName = "preloader" },
    @{ Alias = "rooms0";       BaseName = "rooms0" },
    @{ Alias = "tilesheet0";   BaseName = "tilesheet0" },
    @{ Alias = "tilesheet1";   BaseName = "tilesheet1" }
)

$directImages = @(
    @{ Alias = "titleLogoMask"; Source = "legacy/client/assets/titleLogoMask.png"; Dest = "res/atlas/titleLogoMask.png" },
    @{ Alias = "direct_paris";  Source = "legacy/client/assets/directTextures/paris.png"; Dest = "res/atlas/directTextures/paris.png" },
    @{ Alias = "direct_city";   Source = "legacy/client/assets/directTextures/introCity.png"; Dest = "res/atlas/directTextures/introCity.png" }
)

$fontList = @(
    @{ Alias = "small";  Source = "apk_decoded/assets/assets/fonts/Gnuolane-Reg.ttf"; Dest = "res/font/Gnuolane-Reg.ttf" },
    @{ Alias = "large";  Source = "apk_decoded/assets/assets/fonts/Cicle_Gordita.ttf"; Dest = "res/font/Cicle_Gordita.ttf" },
    @{ Alias = "roof";   Source = "apk_decoded/assets/assets/fonts/Budmo-jiggler.ttf"; Dest = "res/font/Budmo-jiggler.ttf" },
    @{ Alias = "ubuntu"; Source = "apk_decoded/assets/assets/Ubuntu.ttf"; Dest = "res/font/Ubuntu.ttf" }
)

$langList = @(
    @{ Alias = "de"; Source = "legacy/client/lang/de.mo"; Dest = "res/lang/de.mo" },
    @{ Alias = "en"; Source = "legacy/client/lang/en.mo"; Dest = "res/lang/en.mo" },
    @{ Alias = "es"; Source = "legacy/client/lang/es.mo"; Dest = "res/lang/es.mo" },
    @{ Alias = "fr"; Source = "legacy/client/lang/fr.mo"; Dest = "res/lang/fr.mo" },
    @{ Alias = "it"; Source = "legacy/client/lang/it.mo"; Dest = "res/lang/it.mo" },
    @{ Alias = "pt"; Source = "legacy/client/lang/pt.mo"; Dest = "res/lang/pt.mo" }
)

if (-not $Prepare -and -not $Check) {
    # Default to Prepare if neither is specified
    $Prepare = $true
}

if ($Prepare) {
    Write-Host "Preparing Monster Hotel assets into res/..."
    
    # Create target directories
    $directories = @(
        "res\atlas",
        "res\atlas\directTextures",
        "res\audio",
        "res\font",
        "res\lang"
    )
    foreach ($d in $directories) {
        $p = Join-Path $rootDir $d
        if (-not (Test-Path $p)) {
            New-Item -ItemType Directory -Path $p -Force | Out-Null
        }
    }

    $manifestAtlases = @()
    $manifestAudio = @()
    $manifestFonts = @()
    $manifestLang = @()
    $allFiles = @()

    # 1. Atlas files (PNG + XML)
    foreach ($entry in $atlasList) {
        $pngSrcRel = "legacy/client/assets/$($entry.BaseName).png"
        $xmlSrcRel = "legacy/client/assets/$($entry.BaseName).xml"
        $pngDestRel = "res/atlas/$($entry.BaseName).png"
        $xmlDestRel = "res/atlas/$($entry.BaseName).xml"

        $pngSrc = Join-Path $rootDir ($pngSrcRel.Replace('/', '\'))
        $xmlSrc = Join-Path $rootDir ($xmlSrcRel.Replace('/', '\'))
        $pngDest = Join-Path $rootDir ($pngDestRel.Replace('/', '\'))
        $xmlDest = Join-Path $rootDir ($xmlDestRel.Replace('/', '\'))

        if (-not (Test-Path $pngSrc)) { throw "Atlas PNG not found: $pngSrcRel" }
        if (-not (Test-Path $xmlSrc)) { throw "Atlas XML not found: $xmlSrcRel" }

        Copy-Item -Path $pngSrc -Destination $pngDest -Force
        Copy-Item -Path $xmlSrc -Destination $xmlDest -Force

        $pngHash = (Get-FileHash -Path $pngDest -Algorithm SHA256).Hash
        $xmlHash = (Get-FileHash -Path $xmlDest -Algorithm SHA256).Hash
        $pngSize = (Get-Item $pngDest).Length
        $xmlSize = (Get-Item $xmlDest).Length
        $dims = Get-PngDimensions $pngDest

        $manifestAtlases += [PSCustomObject]@{
            alias = $entry.Alias
            baseName = $entry.BaseName
            imagePath = $pngDestRel
            xmlPath = $xmlDestRel
            sourceImage = $pngSrcRel
            sourceXml = $xmlSrcRel
            width = $dims.Width
            height = $dims.Height
            imageSha256 = $pngHash
            xmlSha256 = $xmlHash
            imageSize = $pngSize
            xmlSize = $xmlSize
        }

        $allFiles += [PSCustomObject]@{
            path = $pngDestRel
            category = "atlas"
            alias = "$($entry.Alias).png"
            source = $pngSrcRel
            sha256 = $pngHash
            size = $pngSize
            width = $dims.Width
            height = $dims.Height
        }

        $allFiles += [PSCustomObject]@{
            path = $xmlDestRel
            category = "atlas"
            alias = "$($entry.Alias).xml"
            source = $xmlSrcRel
            sha256 = $xmlHash
            size = $xmlSize
            width = $null
            height = $null
        }
    }

    # 1b. Standalone / direct images
    foreach ($entry in $directImages) {
        $src = Join-Path $rootDir ($entry.Source.Replace('/', '\'))
        $dest = Join-Path $rootDir ($entry.Dest.Replace('/', '\'))

        if (-not (Test-Path $src)) { throw "Direct image not found: $($entry.Source)" }
        $parentDir = Split-Path -Parent $dest
        if (-not (Test-Path $parentDir)) {
            New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        }
        Copy-Item -Path $src -Destination $dest -Force

        $hash = (Get-FileHash -Path $dest -Algorithm SHA256).Hash
        $size = (Get-Item $dest).Length
        $dims = Get-PngDimensions $dest

        $allFiles += [PSCustomObject]@{
            path = $entry.Dest
            category = "atlas"
            alias = $entry.Alias
            source = $entry.Source
            sha256 = $hash
            size = $size
            width = $dims.Width
            height = $dims.Height
        }
    }

    # 2. Audio OGG files from apk_decoded/assets/
    $audioDir = Join-Path $rootDir "apk_decoded\assets"
    $oggFiles = Get-ChildItem -Path $audioDir -Filter *.ogg | Sort-Object Name
    if ($oggFiles.Count -eq 0) { throw "No OGG files found in $audioDir" }

    foreach ($file in $oggFiles) {
        $alias = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
        $srcRel = "apk_decoded/assets/$($file.Name)"
        $destRel = "res/audio/$($file.Name)"
        $dest = Join-Path $rootDir ($destRel.Replace('/', '\'))

        Copy-Item -Path $file.FullName -Destination $dest -Force

        $hash = (Get-FileHash -Path $dest -Algorithm SHA256).Hash
        $size = (Get-Item $dest).Length

        # Categorize sound vs music
        $isMusic = $alias -match "^music_" -or $alias -eq "ambiant"
        $audioType = if ($isMusic) { "music" } else { "sound" }

        $manifestAudio += [PSCustomObject]@{
            alias = $alias
            path = $destRel
            source = $srcRel
            type = $audioType
            size = $size
            sha256 = $hash
        }

        $allFiles += [PSCustomObject]@{
            path = $destRel
            category = "audio"
            alias = $alias
            source = $srcRel
            sha256 = $hash
            size = $size
            width = $null
            height = $null
        }
    }

    # 3. Fonts TTF
    foreach ($entry in $fontList) {
        $src = Join-Path $rootDir ($entry.Source.Replace('/', '\'))
        $dest = Join-Path $rootDir ($entry.Dest.Replace('/', '\'))

        if (-not (Test-Path $src)) { throw "Font not found: $($entry.Source)" }
        Copy-Item -Path $src -Destination $dest -Force

        $hash = (Get-FileHash -Path $dest -Algorithm SHA256).Hash
        $size = (Get-Item $dest).Length

        $manifestFonts += [PSCustomObject]@{
            alias = $entry.Alias
            path = $entry.Dest
            source = $entry.Source
            size = $size
            sha256 = $hash
        }

        $allFiles += [PSCustomObject]@{
            path = $entry.Dest
            category = "font"
            alias = $entry.Alias
            source = $entry.Source
            sha256 = $hash
            size = $size
            width = $null
            height = $null
        }
    }

    # 4. Languages MO
    foreach ($entry in $langList) {
        $src = Join-Path $rootDir ($entry.Source.Replace('/', '\'))
        $dest = Join-Path $rootDir ($entry.Dest.Replace('/', '\'))

        if (-not (Test-Path $src)) { throw "MO file not found: $($entry.Source)" }
        Copy-Item -Path $src -Destination $dest -Force

        $hash = (Get-FileHash -Path $dest -Algorithm SHA256).Hash
        $size = (Get-Item $dest).Length

        $manifestLang += [PSCustomObject]@{
            alias = $entry.Alias
            path = $entry.Dest
            source = $entry.Source
            size = $size
            sha256 = $hash
        }

        $allFiles += [PSCustomObject]@{
            path = $entry.Dest
            category = "lang"
            alias = $entry.Alias
            source = $entry.Source
            sha256 = $hash
            size = $size
            width = $null
            height = $null
        }
    }

    $totalBytes = 0
    foreach ($f in $allFiles) { $totalBytes += $f.size }

    $manifest = [PSCustomObject]@{
        schemaVersion = 1
        generatedAt = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
        stats = [PSCustomObject]@{
            totalFiles = $allFiles.Count
            totalBytes = $totalBytes
            atlasesCount = $manifestAtlases.Count
            directImagesCount = $directImages.Count
            audioCount = $manifestAudio.Count
            fontsCount = $manifestFonts.Count
            languagesCount = $manifestLang.Count
        }
        atlases = $manifestAtlases
        audio = $manifestAudio
        fonts = $manifestFonts
        languages = $manifestLang
        files = ($allFiles | Sort-Object path)
    }

    $json = $manifest | ConvertTo-Json -Depth 10
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($manifestPath, $json, $utf8NoBom)
    Write-Host " [OK] res/manifest.json generated successfully ($($allFiles.Count) files, $totalBytes bytes)."
}

if ($Check) {
    Write-Host "Checking res/manifest.json against disk..."
    if (-not (Test-Path $manifestPath)) {
        throw "res/manifest.json does not exist. Run scripts/PrepareAssets.ps1 -Prepare first."
    }

    $rawJson = [System.IO.File]::ReadAllText($manifestPath, [System.Text.Encoding]::UTF8)
    $manifest = $rawJson | ConvertFrom-Json

    $errors = @()
    $checkedCount = 0

    foreach ($file in $manifest.files) {
        $p = Join-Path $rootDir ($file.path.Replace('/', '\'))
        if (-not (Test-Path $p)) {
            $errors += "MISSING: $($file.path)"
            continue
        }

        $actualSize = (Get-Item $p).Length
        if ($actualSize -ne $file.size) {
            $errors += "SIZE MISMATCH: $($file.path) (expected $($file.size), got $actualSize)"
            continue
        }

        $actualHash = (Get-FileHash -Path $p -Algorithm SHA256).Hash
        if ($actualHash -ne $file.sha256) {
            $errors += "HASH MISMATCH: $($file.path) (expected $($file.sha256), got $actualHash)"
            continue
        }

        if ($file.width -ne $null -and $file.height -ne $null) {
            $dims = Get-PngDimensions $p
            if ($dims.Width -ne $file.width -or $dims.Height -ne $file.height) {
                $errors += "DIMENSION MISMATCH: $($file.path) (expected $($file.width)x$($file.height), got $($dims.Width)x$($dims.Height))"
                continue
            }
        }

        $checkedCount++
    }

    if ($errors.Count -gt 0) {
        Write-Host "Validation failed with $($errors.Count) error(s):" -ForegroundColor Red
        foreach ($err in $errors) {
            Write-Host "  - $err" -ForegroundColor Red
        }
        throw "Asset integrity check failed ($($errors.Count) errors)"
    } else {
        Write-Host " [OK] All $checkedCount assets verified against res/manifest.json (hashes, sizes, dimensions match)."
    }
}
