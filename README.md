# SkyKakapo / Firefox customizations

Compact, centered address bar that shows only the hostname (`claude.ai` instead of
`https://www.claude.ai/chat/...`), with a smooth width animation. Click the bar or press
`Ctrl+L` to see and edit the full URL.

Works on Windows with SkyKakapo or any Firefox-based browser that supports
[fx-autoconfig](https://github.com/MrOtherGuy/fx-autoconfig).

## Extensions

The extensions I use are in this collection:
<https://addons.mozilla.org/en-US/firefox/collections/20210016/base/>

## Contents

```
install.ps1              installs everything into a profile
backup.ps1               copies your live customizations back into this repo
profile/
  user.js                prefs applied at every startup
  chrome/
    userChrome.css       styling
    JS/urlbar-host.uc.js script that shows the hostname label
```

## Install

1. Close the browser completely.
2. Download this repo (Code > Download ZIP) and extract it, or `git clone` it.
3. Find your profile folder: in the browser open `about:support` and click
   **Open Folder** next to *Profile Folder* (copy the path from the Explorer address bar).
4. Open PowerShell in the repo folder and run:

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass
   .\install.ps1
   ```

   It asks for the profile path. You can also pass it directly:

   ```powershell
   .\install.ps1 -ProfilePath "D:\profiles\SkyKakapo\abc123.default-release"
   ```

5. Start the browser, open `about:support` and click **Clear startup cache**.

### Options

| Option | Meaning |
| --- | --- |
| `-ProfilePath` | Profile folder. Prompted if omitted. |
| `-BrowserPath` | Folder containing the browser `.exe`. Default: `%LOCALAPPDATA%\SkyKakapo\current` |
| `-SkipAutoconfig` | Only copy CSS, scripts and `user.js` (no loader install) |
| `-SkipUserJs` | Do not touch your existing `user.js` |
| `-BrowserOnly` | Only put fx-autoconfig's `config.js` and `defaults\pref\config-prefs.js` back into the browser folder. The profile is not touched and not needed. |

The script backs up your existing `chrome` folder and `user.js` into
`<profile>\customization-backup-<timestamp>` before overwriting anything.

fx-autoconfig is downloaded from GitHub during install, pinned to commit `dfdab56` (version 0.10.16) so an
upstream change can't break the scripts. You can also place it yourself in `vendor\fx-autoconfig`, which must
contain `program\` and `profile\`.

## After a browser update

Updates that replace the whole browser folder remove `config.js` and
`defaults\pref\config-prefs.js`. Run `.\install.ps1 -BrowserOnly` to put them back (your profile is not
touched). gamer11's `Update-SkyKakapo.ps1` carries them over to the new version by itself.

## Back up your own changes

```powershell
.\backup.ps1 -ProfilePath "D:\profiles\SkyKakapo\abc123.default-release"
git add -A
git commit -m "Update customizations"
git push
```

`prefs.js` is deliberately not backed up or committed. It contains device identifiers,
file paths and other personal data. `backup.ps1` writes a filtered `prefs-candidates.txt`
(git-ignored) so you can pick individual prefs and add them to `profile/user.js`.

## Security note

`.uc.js` scripts run with full browser privileges. Only install scripts you have read.

## Credits

[fx-autoconfig](https://github.com/MrOtherGuy/fx-autoconfig) by MrOtherGuy (MPL 2.0).
