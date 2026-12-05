<#
.SYNOPSIS
  Installs these SkyKakapo / Firefox customizations into a profile.

.DESCRIPTION
  - Copies profile\chrome\* (userChrome.css, JS scripts, ...) into <profile>\chrome
  - Installs profile\user.js: if the profile already has a user.js, our prefs are appended
    as a managed block (later lines win, re-running updates the block). Use -ReplaceUserJs
    to overwrite the whole file instead.
  - Installs fx-autoconfig (script loader): config.js + config-prefs.js into the
    browser folder, and chrome\utils into the profile
  - Backs up whatever it overwrites into <profile>\customization-backup-<timestamp>

.EXAMPLE
  .\install.ps1
  .\install.ps1 -ProfilePath "D:\profiles\SkyKakapo\abc123.default-release"
  .\install.ps1 -ProfilePath "..." -BrowserPath "$env:LOCALAPPDATA\SkyKakapo\current"
  .\install.ps1 -ProfilePath "..." -SkipAutoconfig     # CSS + user.js only
  .\install.ps1 -ProfilePath "..." -ReplaceUserJs      # overwrite user.js instead of merging
  .\install.ps1 -BrowserOnly                          # only put fx-autoconfig back into the browser folder
                                                       # (after a browser update; the profile is not touched)
#>
[CmdletBinding()]
param(
    [string]$ProfilePath,
    [string]$BrowserPath = (Join-Path $env:LOCALAPPDATA 'SkyKakapo\current'),
    [switch]$SkipAutoconfig,
    [switch]$SkipUserJs,
    [switch]$ReplaceUserJs,
    [switch]$BrowserOnly   # only config.js + defaults\pref\config-prefs.js into the browser folder
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Repo = $PSScriptRoot
# Pinned, so a change upstream can't break the scripts. This commit is fx-autoconfig 0.10.16.
$AutoconfigRef    = 'dfdab5684faffc112b76ccb1d8cab7f75da0102c'
$AutoconfigZipUrl = "https://github.com/MrOtherGuy/fx-autoconfig/archive/$AutoconfigRef.zip"
$ExtensionsUrl    = 'https://addons.mozilla.org/en-US/firefox/collections/20210016/base/'

function Clean-Path([string]$p) {
    if (-not $p) { return '' }
    return $p.Trim().Trim('"').Trim("'").TrimEnd('\')
}

if ($BrowserOnly) { $SkipAutoconfig = $false }

# --- 1. Profile path (not needed with -BrowserOnly) ------------------------
if (-not $BrowserOnly) {
    if (-not $ProfilePath) {
        Write-Host 'Find it in the browser: about:support -> Profile Folder'
        $ProfilePath = Read-Host 'Profile folder path'
    }
    $ProfilePath = Clean-Path $ProfilePath
    if (-not (Test-Path $ProfilePath -PathType Container)) {
        throw "Profile folder not found: $ProfilePath"
    }
    if (-not (Test-Path (Join-Path $ProfilePath 'prefs.js'))) {
        $a = Read-Host 'No prefs.js in this folder, it may not be a profile. Continue? (y/N)'
        if ($a -notmatch '^[yY]') { return }
    }
}

# --- 2. Browser path (needed for autoconfig) -------------------------------
if (-not $SkipAutoconfig) {
    $BrowserPath = Clean-Path $BrowserPath
    while (-not (@('skykakapo.exe', 'firefox.exe') | Where-Object { Test-Path (Join-Path $BrowserPath $_) })) {
        Write-Host "No skykakapo.exe or firefox.exe in: $BrowserPath"
        $BrowserPath = Clean-Path (Read-Host 'Browser folder (the one containing the .exe)')
        if (-not $BrowserPath) { throw 'No browser folder given.' }
    }
}

# --- 3. Make sure the browser is closed ------------------------------------
if (-not $BrowserOnly) {
    $lock = Join-Path $ProfilePath 'parent.lock'
    if (Test-Path $lock) {
        try { $fs = [IO.File]::Open($lock, 'Open', 'ReadWrite', 'None'); $fs.Close() }
        catch { throw 'This profile is in use. Close the browser completely and run again.' }
    }
}
if (-not $SkipAutoconfig) {
    $running = Get-Process -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($BrowserPath, [StringComparison]::OrdinalIgnoreCase) }
    if ($running) { throw 'The browser is running. Close it completely and run again.' }
}

# --- 4. Back up what we are about to overwrite -----------------------------
$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
if (-not $BrowserOnly) {
$backup = Join-Path $ProfilePath "customization-backup-$stamp"
$chrome = Join-Path $ProfilePath 'chrome'
$userJs = Join-Path $ProfilePath 'user.js'
if ((Test-Path $chrome) -or (Test-Path $userJs)) {
    New-Item -ItemType Directory -Force -Path $backup | Out-Null
    if (Test-Path $chrome) { Copy-Item $chrome (Join-Path $backup 'chrome') -Recurse -Force }
    if (Test-Path $userJs) { Copy-Item $userJs $backup -Force }
    Write-Host "Backed up existing files to: $backup"
}

# --- 5. Profile files -------------------------------------------------------
$srcChrome = Join-Path $Repo 'profile\chrome'
if (Test-Path $srcChrome) {
    New-Item -ItemType Directory -Force -Path $chrome | Out-Null
    Copy-Item (Join-Path $srcChrome '*') $chrome -Recurse -Force
    Write-Host 'Copied chrome\ files.'
}
$srcUserJs = Join-Path $Repo 'profile\user.js'
if (-not $SkipUserJs -and (Test-Path $srcUserJs)) {
    if ($ReplaceUserJs -or -not (Test-Path $userJs)) {
        Copy-Item $srcUserJs $userJs -Force
        Write-Host 'Installed user.js.'
    }
    else {
        # Merge: keep the user's own lines, append ours as a managed block (last one wins).
        $begin = '// >>> skykakapo-customizations BEGIN (managed block, re-running install replaces it)'
        $end   = '// <<< skykakapo-customizations END'
        $existing = [IO.File]::ReadAllText($userJs)
        $pattern  = '(?s)\r?\n?' + [regex]::Escape($begin) + '.*?' + [regex]::Escape($end) + '\r?\n?'
        $existing = [regex]::Replace($existing, $pattern, '')
        $block    = [IO.File]::ReadAllText($srcUserJs).Trim()
        $merged   = $existing.TrimEnd() + "`r`n`r`n" + $begin + "`r`n" + $block + "`r`n" + $end + "`r`n"
        [IO.File]::WriteAllText($userJs, $merged, (New-Object Text.UTF8Encoding($false)))
        Write-Host 'Merged prefs into your existing user.js (appended as a managed block).'
    }
}
}   # end of the profile steps (skipped with -BrowserOnly)

# --- 6. fx-autoconfig -------------------------------------------------------
if (-not $SkipAutoconfig) {
    $ac  = Join-Path $Repo 'vendor\fx-autoconfig'
    $tmp = $null
    if (-not (Test-Path (Join-Path $ac 'program\config.js'))) {
        Write-Host 'Downloading fx-autoconfig from GitHub...'
        $tmp = Join-Path $env:TEMP "fx-autoconfig-$stamp"
        $zip = "$tmp.zip"
        Invoke-WebRequest -Uri $AutoconfigZipUrl -OutFile $zip -UseBasicParsing
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
        $found = Get-ChildItem $tmp -Directory -Recurse |
            Where-Object { Test-Path (Join-Path $_.FullName 'program\config.js') } |
            Select-Object -First 1
        if (-not $found) { throw 'Downloaded fx-autoconfig archive has an unexpected layout.' }
        $ac = $found.FullName
    }

    try {
        Copy-Item (Join-Path $ac 'program\config.js') $BrowserPath -Force
        $prefDir = Join-Path $BrowserPath 'defaults\pref'
        New-Item -ItemType Directory -Force -Path $prefDir | Out-Null
        Copy-Item (Join-Path $ac 'program\defaults\pref\config-prefs.js') $prefDir -Force
    }
    catch {
        throw "Could not write to $BrowserPath ($($_.Exception.Message)). If it is under Program Files, run PowerShell as Administrator."
    }

    if (-not $BrowserOnly) {
        $utilsDst = Join-Path $chrome 'utils'
        New-Item -ItemType Directory -Force -Path $chrome | Out-Null
        if (Test-Path $utilsDst) { Remove-Item $utilsDst -Recurse -Force }
        Copy-Item (Join-Path $ac 'profile\chrome\utils') $utilsDst -Recurse -Force
        New-Item -ItemType Directory -Force -Path (Join-Path $chrome 'JS') | Out-Null
    }
    Write-Host "Installed fx-autoconfig into $BrowserPath."

    if ($tmp) {
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item "$tmp.zip" -Force -ErrorAction SilentlyContinue
    }
}

# --- 7. Startup cache -------------------------------------------------------
if (-not $BrowserOnly) {
    $sc = Join-Path $ProfilePath 'startupCache'
    if (Test-Path $sc) { Remove-Item $sc -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
Write-Host 'Done. Start the browser, then open about:support and click "Clear startup cache".'
if (-not $SkipAutoconfig) {
    Write-Host 'After a browser update, config.js and defaults\pref\config-prefs.js must be in the browser folder again: run .\install.ps1 -BrowserOnly.'
}
if (-not $BrowserOnly) { Write-Host "Extensions: $ExtensionsUrl" }