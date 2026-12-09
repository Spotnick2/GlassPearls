<#
    deploy.ps1 - Copy GlassPearls into the Forever AddOns folder.

    The repo keeps "## Version: @project-version@" for the packager; the deployed
    copy gets "dev". The repo copy is never modified.

    The embedded libraries are LibGlass-1.0, LibAccountSync-1.0 and LibCompass-1.0.
    The packager fetches them into Libs\ (.pkgmeta externals); for a dev copy this
    script hands that job to each checkout's own deploy.ps1, which checks the
    checkout, copies only the shipped files and prints its commit.

    Which checkouts (#175): each library at its .pkgmeta pin, what the release
    ships. The shared Use-LibAt.ps1 -Pin -KeepSet makes clean cached copies at
    the pins (References\Tools; wow-dev-tools#79, #131) and prints each one's
    commit; with -PassThru it returns the paths and sets nothing in the session.
    A variable already set wins ($env:LIBGLASS, $env:LIBACCOUNTSYNC,
    $env:LIBCOMPASS), so Use-LibAt.ps1 -Lib LibGlass -PR <n> -Deploy deploys that
    pull request. If a pin can't be resolved (no network for a pin not cached
    yet, an external missing from .pkgmeta), nothing is deployed. -SiblingLibs
    skips the pins, to try local library work: each library is then its
    variable, else the sibling checkout (..\LibGlass, ..\LibAccountSync,
    ..\LibCompass), on whatever branch it is.

    The files copied are the TOC, Bindings.xml, Media\ and every Lua file the
    TOC lists (Pearls\ included), so a new pearl deploys once it is in the TOC.
    /reload loads all of it, new textures and TOC changes included (the porting
    guide's §5, re-measured 2026-11-16).

    Usage:
        pwsh Tools/deploy.ps1
        pwsh Tools/deploy.ps1 -SiblingLibs  # ...with ..\LibGlass, ..\LibAccountSync, ..\LibCompass as they are
        pwsh Tools/deploy.ps1 -AddOnsPath "D:\...\_forever_\Interface\AddOns"
#>

param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [switch]$SiblingLibs
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $AddOnsPath)) { Write-Error "AddOns path not found: $AddOnsPath"; exit 1 }

. (Join-Path $PSScriptRoot "LibGlassPin.ps1")
# The libraries at their .pkgmeta pins (#175), before any library path is read.
# Use-LibAt.ps1 -PassThru returns the paths (a variable already set is kept and
# returned as it is) and sets nothing, so the caller's session is untouched.
# Each library must come back from it: one that doesn't stops the deploy here,
# never a silent sibling (GlassPanel #199). Only -SiblingLibs reads the siblings.
if ($SiblingLibs) {
    $Parent = Split-Path -Parent $RepoRoot
    $LibGlass = if ($env:LIBGLASS) { $env:LIBGLASS } else { Join-Path $Parent "LibGlass" }
    $LibSync = if ($env:LIBACCOUNTSYNC) { $env:LIBACCOUNTSYNC } else { Join-Path $Parent "LibAccountSync" }
    $LibCompass = if ($env:LIBCOMPASS) { $env:LIBCOMPASS } else { Join-Path $Parent "LibCompass" }
} else {
    $useLibAt = "C:\Projects\WoW\References\Tools\Use-LibAt.ps1"
    Write-Host "Libraries at their .pkgmeta pins (-SiblingLibs for the sibling checkouts):" -ForegroundColor Cyan
    $libs = $null
    try {
        $global:LASTEXITCODE = 0
        $libs = & $useLibAt -Repo $RepoRoot -Pin -KeepSet -PassThru |
            Where-Object { $_ -is [Collections.IDictionary] } | Select-Object -Last 1
        if ($LASTEXITCODE -ne 0) { $libs = $null }
    } catch {
        Write-Host $_.Exception.Message -ForegroundColor Red
    }
    $missing = @("LIBGLASS", "LIBACCOUNTSYNC", "LIBCOMPASS") | Where-Object { -not ($libs -and $libs[$_]) }
    if ($missing) {
        Write-Error "the libraries' pins could not be resolved by $useLibAt (no $($missing -join ', ')); nothing was deployed (-SiblingLibs deploys the sibling checkouts)"
        exit 1
    }
    $LibGlass, $LibSync, $LibCompass = $libs["LIBGLASS"], $libs["LIBACCOUNTSYNC"], $libs["LIBCOMPASS"]
}

# The libraries first: their deploys check the checkout and may refuse, and a
# refusal must leave the deployed addon as it was (a new TOC naming a library
# that never arrived loads no frames at all).
foreach ($lib in @(
    @{ Name = "LibGlass"; Path = $LibGlass; Env = "LIBGLASS"; Pin = "Libs/LibGlass-1.0" },
    @{ Name = "LibAccountSync"; Path = $LibSync; Env = "LIBACCOUNTSYNC"; Pin = "Libs/LibAccountSync-1.0" },
    @{ Name = "LibCompass"; Path = $LibCompass; Env = "LIBCOMPASS"; Pin = "Libs/LibCompass-1.0" }
)) {
    if (-not (Test-Path -LiteralPath (Join-Path $lib.Path "Tools\deploy.ps1"))) {
        Write-Error "$($lib.Name) checkout not found at $($lib.Path) (clone github.com/Spotnick2/$($lib.Name) there, or set `$env:$($lib.Env))"
        exit 1
    }
    Write-LibGlassPinStatus $RepoRoot $lib.Path "this deploy tests a library the release won't ship" $lib.Pin
    & pwsh -NoProfile -File (Join-Path $lib.Path "Tools\deploy.ps1") -Addon GlassPearls -AddOnsPath $AddOnsPath
    if ($LASTEXITCODE -ne 0) { Write-Error "$($lib.Name) deploy refused; GlassPearls was not touched"; exit 1 }
}

$dest = Join-Path $AddOnsPath "GlassPearls"
Write-Host "Deploying GlassPearls -> $dest" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $dest | Out-Null
$tocPath = Join-Path $RepoRoot "GlassPearls.toc"
# Bindings.xml isn't in the TOC: the client finds it in the folder by name.
# The textures and sounds in Media\ are read by path (the quest sparkle's stars,
# #79; the world buff sounds, #104).
$media = @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot "Media") -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -in ".tga", ".ogg" } | ForEach-Object { "Media\" + $_.Name })
$files = @("GlassPearls.toc", "Bindings.xml") + $media + @(Get-Content -LiteralPath $tocPath | ForEach-Object { $_.Trim() } |
    Where-Object { $_ -notmatch "^#" -and $_ -match "[.]lua$" })
foreach ($f in $files) {
    $src = Join-Path $RepoRoot $f
    $out = Join-Path $dest $f
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $out) | Out-Null
    if ($f -like "*.toc") {
        (Get-Content -LiteralPath $src -Raw) -replace '## Version: @project-version@', '## Version: dev' |
            Set-Content -LiteralPath $out -NoNewline
    } else {
        Copy-Item -LiteralPath $src -Destination $out -Force
    }
    Write-Host "  $f"
}
# A Lua file dropped from the TOC must not linger where the client finds it.
# Libs\ belongs to the libraries' own deploys.
$keep = $files | ForEach-Object { $_ -replace '/', '\' }
Get-ChildItem -LiteralPath $dest -File -Recurse | Where-Object {
    $rel = $_.FullName.Substring($dest.Length + 1)
    -not $rel.StartsWith("Libs\") -and $keep -notcontains $rel
} | ForEach-Object {
    Write-Host "  removing stale $($_.FullName.Substring($dest.Length + 1))" -ForegroundColor DarkYellow
    Remove-Item -LiteralPath $_.FullName -Force
}

Write-Host ""
Write-Host "In game:  /reload   then   /gpearls (the options window)" -ForegroundColor Green
