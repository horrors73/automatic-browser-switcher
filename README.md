# Automatic Browser Switcher

**Switch your Windows 11 default browser between Brave and Google Chrome with one click on the taskbar.**

[![Latest release](https://img.shields.io/github/v/release/horrors73/automatic-browser-switcher)](https://github.com/horrors73/automatic-browser-switcher/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

## Install

1. **[Download AutomaticBrowserSwitcher-Setup.exe](https://github.com/horrors73/automatic-browser-switcher/releases/latest/download/AutomaticBrowserSwitcher-Setup.exe)**
2. Double-click it and follow the setup. It installs for your user only and needs no administrator rights.
3. To pin it, right-click the **Switch Browser** desktop icon, choose **Show more options** > **Pin to taskbar**.

Windows does not let installers pin to the taskbar, so you do that last click yourself.

> The installer is not code-signed, so Windows may warn about an unknown publisher. If you trust this page, choose **More info** > **Run anyway**.

**Prefer to read the scripts first?** Download [the ZIP](https://github.com/horrors73/automatic-browser-switcher/releases/latest/download/automatic-browser-switcher.zip), choose **Extract All**, then double-click **Install.cmd**.

## Updating

Run the newest setup EXE (or the ZIP's `Install.cmd`) over the old one. You do not need to uninstall first, and your pinned icon keeps working.

**Coming from a git clone, or from a ZIP of version 1.2.0 or earlier?** Those used `%USERPROFILE%\BrowserSwitch\`. Unpin the old taskbar icon and pin the new one, once. The installer tells you if this applies. You can then delete the old folder if you have no changes of your own in it.

## Use

Click **Switch Browser** on the taskbar:

| Current default | After one click |
|---|---|
| Brave | Google Chrome |
| Google Chrome | Brave |
| Any other browser | Brave |

A dark banner at the top center of the screen shows the progress, then the new default. It takes a few seconds. Settings opens invisibly in the background and may take keyboard focus, so wait for **Default is now...** before typing. If you already have Settings open, it is closed. If the switch fails, a red banner stays until you click it.

## Requirements

- Windows 11 with an English display language
- Brave and Google Chrome, both installed for all users (the usual install)

Tested on Windows 11 Pro, build 26200.

## How it works

The script opens the browser's page in Windows Settings, makes that window transparent and click-through, presses **Set default** for you and closes it. It uses only what comes with Windows: no third-party tools, no direct registry edits, and no administrator rights.

The installer:

- copies `Switch-Browser.ps1` to `%LOCALAPPDATA%\Programs\AutomaticBrowserSwitcher\` (the same for the EXE and the ZIP)
- creates a **Switch Browser** shortcut on the desktop and in the Start menu

The ZIP's `Install.cmd` runs with PowerShell's execution policy bypassed for that one run.

## Troubleshooting

| Problem | What to do |
|---|---|
| "Brave / Google Chrome is not installed for all users" | Install that browser for all users, then run the installer again. |
| "Browser not switched. Could not find the 'Set default' button" | Check that your display language is English. A Windows update may also have changed the Settings page. |
| No **Pin to taskbar** in the menu | Drag the desktop icon onto the taskbar. |

## Uninstall

Unpin the taskbar icon first. Then:

- **Setup EXE:** open **Settings** > **Apps** > **Installed apps**, find **Automatic Browser Switcher** and uninstall it.
- **ZIP:** delete the **Switch Browser** shortcuts (desktop and Start menu) and the `%LOCALAPPDATA%\Programs\AutomaticBrowserSwitcher` folder.

## Build the installer

Install [Inno Setup 6](https://jrsoftware.org/isinfo.php), then run `ISCC.exe installer.iss`. The EXE is written to `dist\`.

## License

[MIT](LICENSE). You may use, copy, change and share this software, including commercially, as long as you keep the copyright and license notice. It comes with no warranty.

This project is not affiliated with Brave, Google or Microsoft.
