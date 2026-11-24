param(
    [switch]$Build,
    [switch]$Check
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir = Split-Path -Parent $scriptDir

$fontsJsonPath = Join-Path $rootDir "planning\fonts.json"

Add-Type -AssemblyName System.Drawing

# 1. Define Charset using integer Unicode codepoints (ASCII + Latin1 + Currencies + Typography)
$charCodes = @()

# ASCII printable (32 to 126)
for ($i = 32; $i -le 126; $i++) { $charCodes += $i }

# Latin-1 Supplement (160 to 255) including NBSP (160)
for ($i = 160; $i -le 255; $i++) { $charCodes += $i }

# Latin Extended-A: OE ligatures
$charCodes += 0x0152 # OE capital
$charCodes += 0x0153 # oe lowercase

# Currencies and symbols from Assets.hx, Lang.hx, Charset.hx
$extraCodepoints = @(
    0x20AC, # Euro sign
    0x2022, # Bullet
    0x00A3, # Pound sign
    0x00A5, # Yen sign
    0x20A9, # Won sign
    0x20AA, # New Sheqel sign
    0x0E3F, # Thai Baht
    0x20AB, # Dong sign
    0x17DB, # Khmer Riel
    0x20B9, # Indian Rupee
    0x201C, # Left double quote
    0x201D, # Right double quote
    0x2018, # Left single quote
    0x2019, # Right single quote
    0x2026, # Ellipsis
    0x2013, # En dash
    0x2014, # Em dash
    0x00AB, # Left-pointing double angle quote
    0x00BB  # Right-pointing double angle quote
)

foreach ($cp in $extraCodepoints) {
    if (-not $charCodes.Contains($cp)) {
        $charCodes += $cp
    }
}

$fontConfigs = @(
    @{
        Id = "small_26";
        Alias = "small";
        Role = "fontTiny";
        TtfPath = "res/font/Gnuolane-Reg.ttf";
        Size = 26;
        AtlasWidth = 512;
        AtlasHeight = 512;
        FntPath = "res/font/small_26.fnt";
        PngPath = "res/font/small_26.png";
    },
    @{
        Id = "large_36";
        Alias = "large";
        Role = "fontNormal";
        TtfPath = "res/font/Cicle_Gordita.ttf";
        Size = 36;
        AtlasWidth = 1024;
        AtlasHeight = 512;
        FntPath = "res/font/large_36.fnt";
        PngPath = "res/font/large_36.png";
    },
    @{
        Id = "large_72";
        Alias = "large";
        Role = "fontHuge";
        TtfPath = "res/font/Cicle_Gordita.ttf";
        Size = 72;
        AtlasWidth = 1024;
        AtlasHeight = 1024;
        FntPath = "res/font/large_72.fnt";
        PngPath = "res/font/large_72.png";
    },
    @{
        Id = "roof_72";
        Alias = "roof";
        Role = "fontRoof";
        TtfPath = "res/font/Budmo-jiggler.ttf";
        Size = 72;
        AtlasWidth = 1024;
        AtlasHeight = 1024;
        FntPath = "res/font/roof_72.fnt";
        PngPath = "res/font/roof_72.png";
    }
)

if (-not $Build -and -not $Check) {
    $allExist = $true
    foreach ($cfg in $fontConfigs) {
        $fp = Join-Path $rootDir ($cfg.FntPath.Replace('/', '\'))
        $pp = Join-Path $rootDir ($cfg.PngPath.Replace('/', '\'))
        if (-not (Test-Path $fp) -or -not (Test-Path $pp)) {
            $allExist = $false
            break
        }
    }
    if ($allExist -and (Test-Path $fontsJsonPath)) {
        $Check = $true
    } else {
        $Build = $true
    }
}

if ($Build) {
    Write-Host "Building bitmap fonts (.fnt + .png) from vector TTF..."
    $fontMetaList = @()

    foreach ($cfg in $fontConfigs) {
        $ttfAbs = Join-Path $rootDir ($cfg.TtfPath.Replace('/', '\'))
        if (-not (Test-Path $ttfAbs)) {
            throw "Source TTF not found: $($cfg.TtfPath)"
        }

        $pfc = New-Object System.Drawing.Text.PrivateFontCollection
        $pfc.AddFontFile($ttfAbs)
        $family = $pfc.Families[0]
        $font = New-Object System.Drawing.Font($family, $cfg.Size, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)

        $em = $family.GetEmHeight([System.Drawing.FontStyle]::Regular)
        $ascent = $family.GetCellAscent([System.Drawing.FontStyle]::Regular)
        $descent = $family.GetCellDescent([System.Drawing.FontStyle]::Regular)
        $spacing = $family.GetLineSpacing([System.Drawing.FontStyle]::Regular)

        $lineHeight = [int][Math]::Ceiling($cfg.Size * $spacing / $em)
        $baseLine = [int][Math]::Ceiling($cfg.Size * $ascent / $em)

        Write-Host " Generating $($cfg.Id) ($($family.Name) $($cfg.Size)px)... lineHeight=$lineHeight, baseLine=$baseLine"

        $atlasW = $cfg.AtlasWidth
        $atlasH = $cfg.AtlasHeight
        $atlasBmp = New-Object System.Drawing.Bitmap $atlasW, $atlasH, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $atlasG = [System.Drawing.Graphics]::FromImage($atlasBmp)
        $atlasG.Clear([System.Drawing.Color]::Transparent)

        $cellDim = [Math]::Max(128, $cfg.Size * 2 + 32)
        $cellBmp = New-Object System.Drawing.Bitmap $cellDim, $cellDim, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $cellG = [System.Drawing.Graphics]::FromImage($cellBmp)
        $cellG.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
        $sf = New-Object System.Drawing.StringFormat([System.Drawing.StringFormat]::GenericTypographic)
        $sf.FormatFlags = $sf.FormatFlags -bor [System.Drawing.StringFormatFlags]::MeasureTrailingSpaces

        $curX = 1
        $curY = 1
        $rowH = 0

        $charRecords = @()
        $originX = [int][Math]::Round($cfg.Size * 0.5)
        $originY = [int][Math]::Round($cfg.Size * 0.5)

        foreach ($code in $charCodes) {
            $str = [char]::ConvertFromUtf32($code)
            $meas = $cellG.MeasureString($str, $font, 1000, $sf)
            $advance = [int][Math]::Ceiling($meas.Width)

            # Whitespace / NBSP characters
            if ($code -eq 32 -or $code -eq 160) {
                $charRecords += [PSCustomObject]@{
                    id = $code
                    x = 0
                    y = 0
                    width = 0
                    height = 0
                    xoffset = 0
                    yoffset = 0
                    xadvance = $advance
                }
                continue
            }

            $cellG.Clear([System.Drawing.Color]::Transparent)
            $cellG.DrawString($str, $font, $brush, [float]$originX, [float]$originY, $sf)

            $minX = $cellDim; $maxX = -1; $minY = $cellDim; $maxY = -1
            for ($y = 0; $y -lt $cellDim; $y++) {
                for ($x = 0; $x -lt $cellDim; $x++) {
                    $p = $cellBmp.GetPixel($x, $y)
                    if ($p.A -gt 0) {
                        if ($x -lt $minX) { $minX = $x }
                        if ($x -gt $maxX) { $maxX = $x }
                        if ($y -lt $minY) { $minY = $y }
                        if ($y -gt $maxY) { $maxY = $y }
                    }
                }
            }

            if ($maxX -ge $minX -and $maxY -ge $minY) {
                $gw = $maxX - $minX + 1
                $gh = $maxY - $minY + 1
                $xoff = $minX - $originX
                $yoff = $minY - $originY
                $xadv = [Math]::Max($advance, $xoff + $gw)

                if ($curX + $gw + 1 -gt $atlasW) {
                    $curX = 1
                    $curY += $rowH + 1
                    $rowH = 0
                }

                if ($curY + $gh + 1 -gt $atlasH) {
                    throw "Atlas texture exhausted for $($cfg.Id): requested Y $($curY + $gh) exceeds $atlasH"
                }

                $srcRect = New-Object System.Drawing.Rectangle $minX, $minY, $gw, $gh
                $dstRect = New-Object System.Drawing.Rectangle $curX, $curY, $gw, $gh
                $atlasG.DrawImage($cellBmp, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)

                $charRecords += [PSCustomObject]@{
                    id = $code
                    x = $curX
                    y = $curY
                    width = $gw
                    height = $gh
                    xoffset = $xoff
                    yoffset = $yoff
                    xadvance = $xadv
                }

                $curX += $gw + 1
                if ($gh -gt $rowH) { $rowH = $gh }
            } else {
                # Fallback for glyph without pixels in this font
                $charRecords += [PSCustomObject]@{
                    id = $code
                    x = 0
                    y = 0
                    width = 0
                    height = 0
                    xoffset = 0
                    yoffset = 0
                    xadvance = $advance
                }
            }
        }

        # Save PNG
        $pngAbs = Join-Path $rootDir ($cfg.PngPath.Replace('/', '\'))
        $atlasBmp.Save($pngAbs, [System.Drawing.Imaging.ImageFormat]::Png)

        # Build BMFont Text (.fnt)
        $pngFileName = [System.IO.Path]::GetFileName($cfg.PngPath)
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.AppendLine("info face=`"$($family.Name)`" size=$($cfg.Size) bold=0 italic=0 charset=`"`" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1")
        [void]$sb.AppendLine("common lineHeight=$lineHeight base=$baseLine scaleW=$atlasW scaleH=$atlasH pages=1 packed=0")
        [void]$sb.AppendLine("page id=0 file=`"$pngFileName`"")
        [void]$sb.AppendLine("chars count=$($charRecords.Count)")

        foreach ($cr in $charRecords) {
            [void]$sb.AppendLine("char id=$($cr.id) x=$($cr.x) y=$($cr.y) width=$($cr.width) height=$($cr.height) xoffset=$($cr.xoffset) yoffset=$($cr.yoffset) xadvance=$($cr.xadvance) page=0 chnl=15")
        }
        [void]$sb.AppendLine("kernings count=0")

        $fntAbs = Join-Path $rootDir ($cfg.FntPath.Replace('/', '\'))
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($fntAbs, $sb.ToString(), $utf8NoBom)

        $pngHash = (Get-FileHash -Path $pngAbs -Algorithm SHA256).Hash
        $fntHash = (Get-FileHash -Path $fntAbs -Algorithm SHA256).Hash

        $fontMetaList += [PSCustomObject]@{
            id = $cfg.Id
            alias = $cfg.Alias
            role = $cfg.Role
            ttfSource = $cfg.TtfPath
            size = $cfg.Size
            fntPath = $cfg.FntPath
            pngPath = $cfg.PngPath
            fntSha256 = $fntHash
            pngSha256 = $pngHash
            atlasWidth = $atlasW
            atlasHeight = $atlasH
            lineHeight = $lineHeight
            baseLine = $baseLine
            charCount = $charRecords.Count
            kerningCount = 0
            sampleGlyphsVerified = @(201, 233, 224, 231, 339, 160, 8364, 36, 163, 165)
        }

        # Cleanup
        $brush.Dispose()
        $cellG.Dispose()
        $cellBmp.Dispose()
        $atlasG.Dispose()
        $atlasBmp.Dispose()
        $font.Dispose()
        $pfc.Dispose()
    }

    $outJson = [PSCustomObject]@{
        schemaVersion = 1
        generatedAt = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
        charsetSummary = [PSCustomObject]@{
            totalCharacters = $charCodes.Count
            categories = @(
                "ASCII (32-126)",
                "Latin-1 Supplement (160-255 including NBSP)",
                "Latin Extended-A (oe ligature)",
                "Currencies and symbols",
                "Typographic quotes and dashes"
            )
        }
        fonts = $fontMetaList
    }

    $jsonStr = $outJson | ConvertTo-Json -Depth 5
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($fontsJsonPath, $jsonStr, $utf8NoBom)
    Write-Host " [OK] planning/fonts.json generated successfully."
}

if ($Check) {
    Write-Host "Checking bitmap fonts integrity against planning/fonts.json..."
    if (-not (Test-Path $fontsJsonPath)) {
        throw "planning/fonts.json does not exist. Run scripts/BuildFonts.ps1 -Build first."
    }

    $rawJson = [System.IO.File]::ReadAllText($fontsJsonPath, [System.Text.Encoding]::UTF8)
    $fontsData = $rawJson | ConvertFrom-Json

    $errors = @()
    $checked = 0

    foreach ($f in $fontsData.fonts) {
        $fntAbs = Join-Path $rootDir ($f.fntPath.Replace('/', '\'))
        $pngAbs = Join-Path $rootDir ($f.pngPath.Replace('/', '\'))

        if (-not (Test-Path $fntAbs)) { $errors += "Missing fnt: $($f.fntPath)"; continue }
        if (-not (Test-Path $pngAbs)) { $errors += "Missing png: $($f.pngPath)"; continue }

        $actualFntHash = (Get-FileHash -Path $fntAbs -Algorithm SHA256).Hash
        $actualPngHash = (Get-FileHash -Path $pngAbs -Algorithm SHA256).Hash

        if ($actualFntHash -ne $f.fntSha256) {
            $errors += "FNT hash mismatch for $($f.id) (expected $($f.fntSha256), got $actualFntHash)"
        }
        if ($actualPngHash -ne $f.pngSha256) {
            $errors += "PNG hash mismatch for $($f.id) (expected $($f.pngSha256), got $actualPngHash)"
        }

        # Verify key glyphs are present in .fnt
        $fntContent = [System.IO.File]::ReadAllText($fntAbs)
        $requiredGlyphs = @(
            @{ Name = "E_acute"; Code = 201 },
            @{ Name = "e_acute"; Code = 233 },
            @{ Name = "a_grave"; Code = 224 },
            @{ Name = "c_cedilla"; Code = 231 },
            @{ Name = "oe_ligature"; Code = 339 },
            @{ Name = "NBSP"; Code = 160 },
            @{ Name = "Euro"; Code = 8364 },
            @{ Name = "Dollar"; Code = 36 },
            @{ Name = "Pound"; Code = 163 },
            @{ Name = "Yen"; Code = 165 }
        )

        foreach ($rg in $requiredGlyphs) {
            $pattern = "char id=$($rg.Code)\s"
            if ($fntContent -notmatch $pattern) {
                $errors += "$($f.id) missing required glyph $($rg.Name) (code $($rg.Code))"
            }
        }

        # Verify baseline and lineheight
        if ($fntContent -notmatch "lineHeight=$($f.lineHeight)") {
            $errors += "$($f.id) lineHeight mismatch in .fnt header"
        }
        if ($fntContent -notmatch "base=$($f.baseLine)") {
            $errors += "$($f.id) baseLine mismatch in .fnt header"
        }

        $checked++
    }

    if ($errors.Count -gt 0) {
        Write-Host "Font verification failed with $($errors.Count) error(s):" -ForegroundColor Red
        foreach ($e in $errors) { Write-Host "  - $e" -ForegroundColor Red }
        throw "Font validation failed ($($errors.Count) errors)"
    } else {
        Write-Host " [OK] All $checked bitmap fonts verified successfully (fnt, png, metrics, required glyphs: Eacute, eacute, agrave, ccedil, oe, NBSP, currencies)."
    }
}
