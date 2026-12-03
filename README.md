# Automatic Browser Switcher

**Switch your Windows 11 default browser between Brave and Google Chrome with one click on the taskbar.**

[![Latest release](https://img.shields.io/github/v/release/horrors73/automatic-browser-switcher)](https://github.com/horrors73/automatic-browser-switcher/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

## Install

1. **[Download the ZIP](https://github.com/horrors73/automatic-browser-switcher/releases/latest/download/automatic-browser-switcher.zip)**
2. Right-click it and choose **Extract All**.
3. Double-click **Install.cmd**.
4. When asked to pin, click **Yes**. Then right-click the highlighted icon, choose **Show more options** > **Pin to taskbar**.

Windows does not let installers pin to the taskbar, so you do that last click yourself.

> Windows may show a security warning because the files were downloaded. The scripts are short and readable, so you can check them before running.

## Use

Click **Switch Browser** on the taskbar:

| Current default | After one click |
|---|---|
| Brave | Google Chrome |
| Google Chrome | Brave |
| Any other browser | Brave |

A Settings window opens and closes by itself, then a notice shows the new default. It takes a few seconds. Leave the mouse and keyboard alone until the notice appears.

## Requirements

- Windows 11 with an English display language
- Brave and Google Chrome, both installed for all users (the usual install)

Tested on Windows 11 Pro, build 26200.

## How it works

The script opens the browser's page in Windows Settings, presses **Set default** for you and closes the window. It uses only what comes with Windows: no third-party tools, no direct registry edits, and no administrator rights.

The installer:

- copies `Switch-Browser.ps1` to `%USERPROFILE%\BrowserSwitch\`
- creates a **Switch Browser** shortcut on the desktop and in the Start menu
- runs with PowerShell's execution policy bypassed for that one run

## Troubleshooting

| Problem | What to do |
|---|---|
| "Brave / Google Chrome is not installed for all users" | Install that browser for all users, then run `Install.cmd` again. |
| "Not switched. Could not find the 'Set default' button" | Check that your display language is English. A Windows update may also have changed the Settings page. |
| No **Pin to taskbar** in the menu | Drag the desktop icon onto the taskbar. |

## Uninstall

Unpin the taskbar icon, then delete the **Switch Browser** shortcuts (desktop and Start menu) and the `%USERPROFILE%\BrowserSwitch` folder.

## License

[MIT](LICENSE). You may use, copy, change and share this software, including commercially, as long as you keep the copyright and license notice. It comes with no warranty.

This project is not affiliated with Brave, Google or Microsoft.
