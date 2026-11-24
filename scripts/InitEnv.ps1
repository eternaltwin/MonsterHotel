# Use the pinned toolchain provisioned for this checkout or deployment runner.
$toolRoot = if ($env:MH_TOOLS_DIR) { $env:MH_TOOLS_DIR } else { Join-Path (Split-Path -Parent $PSScriptRoot) '.tools' }
$toolRoot = (Resolve-Path -ErrorAction Stop -LiteralPath $toolRoot).Path
$windowsBuild = [Environment]::OSVersion.Platform -eq 'Win32NT'
$haxeDir = Join-Path $toolRoot 'haxe'
$hlDir = Join-Path $toolRoot 'hashlink'
$nekoDir = Join-Path $toolRoot 'neko'
$suffix = if ($windowsBuild) { '.exe' } else { '' }
foreach ($binary in @((Join-Path $haxeDir "haxe$suffix"), (Join-Path $haxeDir "haxelib$suffix"), (Join-Path $hlDir "hl$suffix"))) {
    if (!(Test-Path -LiteralPath $binary -PathType Leaf)) { throw "Missing project tool: $binary" }
}
$env:HAXEPATH = $haxeDir
$env:NEKOPATH = $nekoDir
$env:HAXE_STD_PATH = Join-Path $haxeDir 'std'
$env:HAXELIB_PATH = Join-Path $toolRoot 'haxelib_repo'
$env:PATH = (@($haxeDir,$nekoDir,$hlDir,(Join-Path $toolRoot 'gcc/bin'),$env:PATH) -join [IO.Path]::PathSeparator)
if (!$windowsBuild) {
    $env:LD_LIBRARY_PATH = (@($hlDir,$nekoDir,$env:LD_LIBRARY_PATH) | Where-Object { $_ }) -join ':'
}
