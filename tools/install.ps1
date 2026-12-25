# Copies the addon into the game. Run it after every edit, then /reload in the game.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\install.ps1            # copy
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\install.ps1 -Remove    # take it out again
#   ... -AddOns '<another game folder>\Interface\AddOns'                             # another client
#
# It mirrors  <project>\Keepglow  to  <game>\Interface\AddOns\Keepglow. Files removed from the
# project are removed from the copy too. A new file in the addon needs a full restart of the
# game to be seen; after that /reload is enough. The saved data lives elsewhere (WTF\...) and
# is never touched.
#
# (Keepbag's tools\install.ps1, same author, for one folder. A copy, not a folder link: on this
# Windows build a link made without administrator rights is an "untrusted mount point" that
# some programs refuse to read through.)
param(
    [string]$AddOns = 'D:\Games\World of Warcraft\_forever_\Interface\AddOns',
    [switch]$Remove
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$name = 'Keepglow'
$toc = "$name.toc"
$source = Join-Path $root $name
$target = Join-Path $AddOns $name

if (-not (Test-Path -LiteralPath $AddOns)) { throw "AddOns folder not found: $AddOns" }
if (-not (Test-Path -LiteralPath (Join-Path $source $toc))) { throw "Addon source not found: $source" }

if (Test-Path -LiteralPath $target) {
    $item = Get-Item -LiteralPath $target -Force
    if ($item.LinkType) { throw "$target is a link. Remove it by hand first." }
    if ((Get-ChildItem -LiteralPath $target -Force | Measure-Object).Count -gt 0 -and
        -not (Test-Path -LiteralPath (Join-Path $target $toc))) {
        # Mirroring deletes what isn't in the project, so only ever mirror onto our own copy
        throw "$target exists and is not a copy of $name. Move it away first."
    }
}

if ($Remove) {
    if (Test-Path -LiteralPath $target) {
        Remove-Item -LiteralPath $target -Recurse -Force -Confirm:$false
        Write-Output "Removed $target"
    }
    exit 0
}

robocopy $source $target /MIR /NJH /NJS /NDL /NP /NFL | Out-Null
# robocopy: 0 to 7 are success, 8 and up are errors
if ($LASTEXITCODE -ge 8) { throw "robocopy failed with code $LASTEXITCODE" }
$count = (Get-ChildItem -LiteralPath $target -Recurse -File | Measure-Object).Count
Write-Output "Copied $count files to $target"
exit 0
