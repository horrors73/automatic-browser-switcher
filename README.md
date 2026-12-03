# Automatic Browser Switcher

One taskbar click toggles the Windows 11 default browser between **Brave** and **Google Chrome**.

The script opens the browser's page in Windows Settings, presses **Set default**, closes the window and shows a short notice. It needs no third-party tools. If the current default is any other browser, a click sets Brave.

Tested on Windows 11 Pro, build 26200, with an English display language. It looks for a window titled `Settings`, so other display languages need that name changed. A Windows update that changes the Settings page could break it.

## Requirements

Windows 11 with both Brave and Google Chrome installed for all users (the usual install under `Program Files`). A browser installed for one user only is not supported.

## Install

1. Download [automatic-browser-switcher.zip](https://github.com/horrors73/automatic-browser-switcher/releases/latest/download/automatic-browser-switcher.zip).
2. Right-click the ZIP and choose **Extract All**.
3. Double-click **Install.cmd**. If Windows shows a security warning, choose to run it only if you downloaded it from this page.
4. When asked to pin, click **Yes**, then right-click the highlighted icon > **Show more options** > **Pin to taskbar**.

Windows does not let installers pin to the taskbar, so step 4 is done by hand.

The installer copies the script to `%USERPROFILE%\BrowserSwitch\` and creates desktop and Start menu shortcuts. It runs with PowerShell's execution policy bypassed for that one run.

## Uninstall

Unpin the taskbar icon, then delete the two **Switch Browser** shortcuts (desktop and Start menu) and the `%USERPROFILE%\BrowserSwitch` folder.

## License

[MIT](LICENSE)
