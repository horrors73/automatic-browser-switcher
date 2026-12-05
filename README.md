# Automatic Browser Switcher

**Switch your Windows 11 default browser between Brave and Google Chrome with one click on the taskbar.**

[![Latest release](https://img.shields.io/github/v/release/horrors73/automatic-browser-switcher)](https://github.com/horrors73/automatic-browser-switcher/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

## Install

1. **[Download AutomaticBrowserSwitcher-Setup.exe](https://github.com/horrors73/automatic-browser-switcher/releases/latest/download/AutomaticBrowserSwitcher-Setup.exe)**
2. Double-click it and follow the setup. It shows the [privacy, security and terms](setup/TERMS.txt) to accept, then how to use the app. It installs for your user only and needs no administrator rights.
3. To pin it, right-click the **Switch Browser** desktop icon, choose **Show more options** > **Pin to taskbar**.

Windows does not let installers pin to the taskbar, so you do that last click yourself.

> The installer is not code-signed, so Windows may warn about an unknown publisher. If you trust this page, choose **More info** > **Run anyway**.

## Updating

From version 1.6.0, the app offers updates itself. After every successful switch it asks GitHub for the latest version (older versions check less often: every 30 minutes at most from 1.7.1, once a day before that). If there is a newer one, a capsule asks whether to update. Nothing is downloaded or installed unless you press **Update**; **Not now**, or no answer, asks again at the next check.

Before running a download, the app checks it against the SHA-256 that GitHub publishes for the file. From version 1.7.0 it also requires a signature made with the project's private key, which is not stored on GitHub, so taking over the GitHub account is not enough to push an update to installed copies. This is not a Windows code-signing certificate: it does not change what Windows shows when you download the setup yourself.

To update by hand, or from an older version, run the newest setup EXE. It recognises an existing install and a pinned button, and leaves out the steps you have already done. You do not need to uninstall, unpin or pin again: it replaces the script and shortcuts, points an existing Switch Browser taskbar icon at the new install and redraws its icon. The first click right after an update may do nothing; click it again.

## Use

Click **Switch Browser** on the taskbar:

| Current default | After one click |
|---|---|
| Brave | Google Chrome |
| Google Chrome | Brave |
| Any other browser | Brave |

A small glass capsule drops in from the top of the screen. Once the default has changed, the browser icon slides across it in a blue drop: Brave is on the left, Chrome on the right. It takes a few seconds. From version 1.8.2, Settings starts while the capsule is still falling, and the icons are redrawn only when a browser or the app has changed, so the default changes sooner. Settings opens invisibly in the background and may take keyboard focus, so wait for **... is default** before typing. If you already have Settings open, it is closed. If the switch fails, the capsule shakes, turns its edge red and stays until you click it.

## The icon

The icon shows which browser is your default:

| Icon | Default browser |
|---|---|
| A lion shield in red, green and yellow, with a black-lined face | Brave |
| A red, yellow and green ring with an orange lion in the middle | Google Chrome |

It is drawn on your PC from the icons of your installed browsers (the setup program does the same for its pictures). The only Brave or Google artwork in this project is the setup file's own icon (`setup\app.ico`): the Brave lion in Chrome's colours, a modified version of their logos. The icon changes when you use Switch Browser. If you change the default in Windows Settings instead, it catches up the next time you click the button.

Changes in each version, and what the branches hold: [CHANGELOG.md](CHANGELOG.md).

## Requirements

- Windows 11 with an English display language
- Brave and Google Chrome, both installed for all users (the usual install)

Tested on Windows 11 Pro, build 26200.

## How it works

The script opens the browser's page in Windows Settings, makes that window transparent and click-through, presses **Set default** for you and closes it. It uses only what comes with Windows: no third-party tools, no direct registry edits, and no administrator rights.

The installer:

- copies `Switch-Browser.ps1`, `Update.ps1`, `Banner.ps1`, the public update keys, the license and the terms to `%LOCALAPPDATA%\Programs\AutomaticBrowserSwitcher\`
- creates a **Switch Browser** shortcut on the desktop and in the Start menu
- draws the icon for your current default browser into `%LOCALAPPDATA%\AutomaticBrowserSwitcher\`

After a switch, the script points the shortcuts and taskbar pin at the icon for the new default, redrawing it only if needed.

## Troubleshooting

| Problem | What to do |
|---|---|
| "Brave / Google Chrome is not installed for all users" | Install that browser for all users, then run the installer again. |
| "Browser not switched. Could not find the 'Set default' button" | Check that your display language is English. A Windows update may also have changed the Settings page. |
| No **Pin to taskbar** in the menu | Drag the desktop icon onto the taskbar. |
| A click on the taskbar icon does nothing, or starts late | Known issue. If nothing drops from the top after a few seconds, click again. |

## Privacy

No account, analytics or tracking. The only internet use is the update check with GitHub. Details and terms: [setup/TERMS.txt](setup/TERMS.txt).

## Uninstall

Unpin the taskbar icon first. Then open **Settings** > **Apps** > **Installed apps**, find **Automatic Browser Switcher** and uninstall it.

## Build the installer

Install [Inno Setup 6](https://jrsoftware.org/isinfo.php), then run `ISCC.exe installer.iss`. The EXE is written to `dist\`. The setup program's own artwork is in `setup\`; `setup\Make-Art.ps1` redraws the pictures. `setup\app.ico` is a copy of the icon the app draws when Brave is the default. `ISCC.exe /DPreview installer.iss` builds a setup for looking at the pages, which touches no pins, shortcuts or settings; never publish that one.

## Releasing (maintainer)

One time: run `tools\New-SigningKeys.ps1` in PowerShell 7 and follow what it prints. Commit the `update-keys.json` it writes.

Optional: `tools\Save-Passphrase.ps1` stores the main key's passphrase on this PC, encrypted for your Windows account, so that signing does not ask for it.

For each release: raise `AppVer` in `installer.iss`, set `ReleaseName` (it may be empty), add the version to `CHANGELOG.md`, build, run `tools\Sign-Release.ps1`, then publish a GitHub release tagged `v<version>` with both `AutomaticBrowserSwitcher-Setup.exe` and `AutomaticBrowserSwitcher-Setup.exe.sig`. The app ignores a release without the signature, and looks for exactly those two names. A copy of the EXE named with the version and release name (`ReleaseName` in `installer.iss`) may be attached as well.

## Forking

You are welcome to fork this and build on it. Before you give your build to anyone, make it your own. Otherwise it keeps looking for updates here, and a newer release from this project can replace your version.

1. In `Update.ps1`, set `$UpdateRepo` to your repository.
2. Run `tools\New-SigningKeys.ps1` in PowerShell 7. It replaces `update-keys.json` with your public keys; commit that file. Never commit the private keys.
3. In `installer.iss`, change `AppId` to a new GUID, and change `AppName`, `AppPublisher`, `AppPublisherURL` and `UninstallDisplayName`. Put the same GUID in `Get-InstalledVersion` in `Update.ps1`, or your app will never check for updates.
4. So that your app and this one can be installed side by side, also replace the name `AutomaticBrowserSwitcher` (install folder, data folder, mutex and setup file name, in the scripts, `installer.iss` and `tools\`) and the **Switch Browser** shortcut name. The installer repoints any taskbar pin that runs a `Switch-Browser.ps1`, so rename the script too.

Also put your own name, links and privacy details in `setup\TERMS.txt`.

Keep the copyright line in `LICENSE`; you may add your own beside it.

Pull requests are welcome too.

## License

[MIT](LICENSE). You may use, copy, change and share this software, including commercially, as long as you keep the copyright and license notice. It comes with no warranty.

This project is not affiliated with Brave, Google or Microsoft. Brave and Chrome names and logos are trademarks of their owners.
