<#
.SYNOPSIS
  Copies your customizations FROM a profile INTO this repo, ready to commit.

.DESCRIPTION
  - profile\chrome  -> repo\profile\chrome   (skips fx-autoconfig's own files: utils\, CSS\, resources\,
                                             test.uc.js, userChrome_ag_css.sys.mjs, userChrome_au_css.uc.js)
  - user.js         -> repo\profile\user.js   (old repo copy saved as user.js.bak first; -SkipUserJs to leave it)
  - prefs.js is NEVER copied. It holds device IDs, paths and other personal data.
    Instead a filtered list of your changed prefs is written to prefs-candidates.txt
    (git-ignored). Read it and move the ones you want into profile\user.js by hand.

.EXAMPLE
  .\backup.ps1 -ProfilePath "D:\profiles\SkyKakapo\abc123.default-release"
#>
[CmdletBinding()]
param(
    [string]$ProfilePath,
    [switch]$SkipUserJs
)

$ErrorActionPreference = 'Stop'
$Repo = $PSScriptRoot

if (-not $ProfilePath) {
    Write-Host 'Find it in the browser: about:support -> Profile Folder'
    $ProfilePath = Read-Host 'Profile folder path'
}
$ProfilePath = $ProfilePath.Trim().Trim('"').Trim("'").TrimEnd('\')
if (-not (Test-Path $ProfilePath -PathType Container)) { throw "Profile folder not found: $ProfilePath" }

# chrome folder (only YOUR files, not fx-autoconfig's)
$srcChrome = Join-Path $ProfilePath 'chrome'
$dstChrome = Join-Path $Repo 'profile\chrome'
if (Test-Path $srcChrome) {
    New-Item -ItemType Directory -Force -Path $dstChrome | Out-Null
    $loaderDirs  = @('utils', 'CSS', 'resources', 'JS')
    $loaderFiles = @('test.uc.js', 'userChrome_ag_css.sys.mjs', 'userChrome_au_css.uc.js')

    Get-ChildItem $srcChrome -Force | Where-Object { $_.Name -notin $loaderDirs } |
        Copy-Item -Destination $dstChrome -Recurse -Force

    $srcJs = Join-Path $srcChrome 'JS'
    if (Test-Path $srcJs) {
        $dstJs = Join-Path $dstChrome 'JS'
        New-Item -ItemType Directory -Force -Path $dstJs | Out-Null
        Get-ChildItem $srcJs -Force | Where-Object { $_.Name -notin $loaderFiles } |
            Copy-Item -Destination $dstJs -Recurse -Force
    }
    Write-Host "Copied your chrome files -> $dstChrome"
}

# user.js
$srcUserJs = Join-Path $ProfilePath 'user.js'
$dstUserJs = Join-Path $Repo 'profile\user.js'
if (-not $SkipUserJs -and (Test-Path $srcUserJs)) {
    if (Test-Path $dstUserJs) { Copy-Item $dstUserJs "$dstUserJs.bak" -Force }
    Copy-Item $srcUserJs $dstUserJs -Force
    Write-Host 'Copied user.js (previous repo copy saved as user.js.bak)'
}

# prefs.js -> review list (best effort filter)
$prefs = Join-Path $ProfilePath 'prefs.js'
if (Test-Path $prefs) {
    $skip = @(
        'app.', 'datareporting.', 'distribution.', 'doh-rollout.', 'identity.', 'services.', 'storage.',
        'toolkit.startup', 'toolkit.telemetry', 'browser.startup.', 'browser.migration', 'browser.region',
        'browser.places', 'browser.bookmarks', 'browser.download.dir', 'browser.download.lastDir',
        'browser.shell', 'browser.laterrun', 'browser.pageActions', 'browser.newtabpage.storageVersion',
        'extensions.webextensions.', 'extensions.xpiState', 'extensions.lastApp', 'extensions.databaseSchema',
        'extensions.getAddons', 'extensions.ui.', 'signon.', 'sync.', 'media.gmp', 'places.', 'pdfjs.',
        'security.sandbox', 'dom.push', 'gfx.', 'devtools.', 'idle.', 'print.', 'privacy.sanitize.pending'
    )
    $out = foreach ($line in Get-Content $prefs) {
        if ($line -notmatch '^user_pref\("([^"]+)"') { continue }
        $name = $Matches[1]
        if ($skip | Where-Object { $name.StartsWith($_) }) { continue }
        if ($line -match '[A-Za-z]:\\\\' -or $line -match '@') { continue }   # paths, emails
        $line
    }
    $file = Join-Path $Repo 'prefs-candidates.txt'
    $out | Set-Content -Path $file -Encoding UTF8
    Write-Host "Wrote $(@($out).Count) candidate prefs to prefs-candidates.txt (review before using; git-ignored)."
}

Write-Host ''
Write-Host 'Next: git add -A; git commit; git push'