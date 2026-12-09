<p align="center"><img src="docs/banner.svg" width="100%" alt="Switch Browser: Brave or Chrome, one click on the Windows 11 taskbar"></p>

<h1 align="center">Automatic Browser Switcher</h1>

<p align="center"><b>Switch between <a href="https://brave.com">Brave</a> and <a href="https://www.google.com/chrome/">Google Chrome</a> with one click on the Windows 11 taskbar: every web link then opens in the one you chose.</b></p>

<p align="center">
  <a href="https://github.com/horrors73/automatic-browser-switcher/releases/latest"><img src="https://img.shields.io/github/v/release/horrors73/automatic-browser-switcher?label=release&color=FB542B" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Brave-FB542B?logo=brave&logoColor=white" alt="Brave">
  <img src="https://img.shields.io/badge/Chrome-4285F4?logo=googlechrome&logoColor=white" alt="Chrome">
  <img src="https://img.shields.io/badge/Windows%2011-0078D4?logo=windows11&logoColor=white" alt="Windows 11">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-34A853" alt="License: MIT"></a>
</p>

<p align="center">
  <a href="https://github.com/horrors73/automatic-browser-switcher/releases/latest/download/AutomaticBrowserSwitcher-Setup.exe"><img src="https://img.shields.io/badge/Download-Setup.exe-4285F4?style=for-the-badge&logo=windows11&logoColor=white" alt="Download the setup"></a>
</p>

| :zap: Fast | :bell: Light notification | :gear: Settings | :lock: Signed updates | :no_entry_sign: No tracking |
|:---:|:---:|:---:|:---:|:---:|
| A switch takes about 0.1 s | Under 0.1 s, waits while you hover | Style, place, time on screen | Only updates signed with the project's key | Links are never saved or sent |

<p align="center"><img src="docs/stripe.svg" width="100%" height="6" alt=""></p>

## Install

1. **[Download AutomaticBrowserSwitcher-Setup.exe](https://github.com/horrors73/automatic-browser-switcher/releases/latest/download/AutomaticBrowserSwitcher-Setup.exe)**
2. Double-click it and follow the setup. It shows the [privacy, security and terms](setup/TERMS.txt) to accept and how the app works. It installs for your user only; Windows asks for administrator permission once, to stop the browsers asking to be default (you can say no).
3. At the end it sets up fast switching: it makes Switch Browser your default browser, pressing **Set default** in Windows Settings for you, unseen (a notification says when it is on).
4. To pin it, right-click the **Switch Browser** desktop icon, choose **Show more options** > **Pin to taskbar**.

> [!TIP]
> Windows does not let installers pin to the taskbar, so you do that last click yourself.

> [!IMPORTANT]
> The installer is not code-signed, so Windows may warn about an unknown publisher. If you trust this page, choose **More info** > **Run anyway**.

<p align="center"><img src="docs/stripe.svg" width="100%" height="6" alt=""></p>

## Why I made this

I use both Brave and Google Chrome, for different things, and I kept needing links to open in one and then the other. Windows makes that a chore: every change meant opening **Settings > Apps > Default apps**, finding the browser, pressing **Set default**, and closing Settings again. Several times a day. And each browser kept asking to be made the default anyway.

So I made a button for the taskbar. The first versions pressed **Set default** for me, with Settings hidden, which worked but took a few seconds each time. In 2.0 Switch Browser itself became the default browser and just passes each link on to the one I chose, so switching now takes a tenth of a second, and the browsers have stopped asking.

<p align="center"><img src="docs/stripe.svg" width="100%" height="6" alt=""></p>

## Updating

From version 1.6.0, the app offers updates itself. After every successful switch it asks GitHub for the latest version (older versions check less often: every 30 minutes at most from 1.7.1, once a day before that). If there is a newer one, a capsule asks whether to update. Nothing is downloaded or installed unless you press **Update**; **Not now**, or no answer, asks again at the next check.

Before running a download, the app checks it against the SHA-256 that GitHub publishes for the file. From version 1.7.0 it also requires a signature made with the project's private key, which is not stored on GitHub, so taking over the GitHub account is not enough to push an update to installed copies. This is not a Windows code-signing certificate: it does not change what Windows shows when you download the setup yourself.

To update by hand, or from an older version, run the newest setup EXE. It recognises an existing install and a pinned button, and leaves out the steps you have already done. You do not need to uninstall, unpin or pin again: it replaces the script and shortcuts, points an existing Switch Browser taskbar icon at the new install and redraws its icon. The first click right after an update may do nothing; click it again.

## Use

Click **Switch Browser** on the taskbar:

| Current default | After one click |
|---|---|
| ![](https://img.shields.io/badge/Brave-FB542B?logo=brave&logoColor=white) | ![](https://img.shields.io/badge/Chrome-4285F4?logo=googlechrome&logoColor=white) |
| ![](https://img.shields.io/badge/Chrome-4285F4?logo=googlechrome&logoColor=white) | ![](https://img.shields.io/badge/Brave-FB542B?logo=brave&logoColor=white) |
| Any other browser | ![](https://img.shields.io/badge/Brave-FB542B?logo=brave&logoColor=white) |

With fast switching (from 2.0) the switch takes about 0.1 s. A notification at the top of the screen says **Switched to Brave** or **Switched to Chrome**. It stays for 5 seconds, waits while your pointer is over it, and opens **Settings** when you click it:

| Setting | Choices |
|---|---|
| Style | **Light** (the default: quickest, smallest), **Rich** (the glass capsule with the sliding toggle), or **Auto** (Light when Windows animations are off or battery saver is on) |
| Position | Top centre, or top right below a maximised window's buttons |
| Stays on screen | 3, 5 or 8 seconds |
| Taskbar icon effect | **Drop** (the default: the new icon falls onto the pin and bounces), **Wobble**, **Pop** or **None** |

Settings is also in the Start menu as **Switch Browser Settings**.

Until fast switching is set up, a click works the 1.x way: Windows Settings opens invisibly in the background and **Set default** is pressed for you. That takes a few seconds and may take keyboard focus, so wait for **... is default** before typing. If you already have Settings open, it is closed. If the switch fails, the capsule shakes, turns its edge red and stays until you click it.

## The icon

The icon shows which browser is your default:

| Icon | Default browser |
|---|---|
| A lion shield in red, green and yellow, with a black-lined face | Brave |
| A red, yellow and green ring with an orange lion in the middle | Google Chrome |

It is drawn on your PC from the icons of your installed browsers (the setup program does the same for its pictures). The only Brave or Google artwork in this project is the setup file's own icon (`setup\app.ico`): the Brave lion in Chrome's colours, a modified version of their logos. The icon changes when you use Switch Browser, within a second of the click, with the effect chosen in Settings. Windows cannot animate pinned icons, so the effect is a small see-through window drawn over the pin for about half a second, while Windows redraws the real icon underneath; it is found with Windows' accessibility interface, as screen readers do, and the old icon is covered with the taskbar's own colours copied from just beside it. It keeps where the pin is and a 24 x 24 picture of the pin's icon, so later switches skip the lookup while that icon is still at that spot (with two Switch Browser pins it always looks up). Nothing else of your screen is saved, and nothing is sent. With the taskbar hidden, or the pin not on the main taskbar, the icon just changes. If you change the default in Windows Settings instead, it catches up the next time you click the button.

Changes in each version, and what the branches hold: [CHANGELOG.md](CHANGELOG.md).

## Requirements

- Windows 11 with an English display language
- Brave and Google Chrome, both installed for all users (the usual install)

Tested on Windows 11 Pro, build 26200.

## How it works

**Fast switching.** `SwitchBrowser.exe` (source in `src\`, built with the C# compiler that comes with Windows) registers for your user as a browser, **Switch Browser**. Once it is the Windows default, every web link goes to it, and it starts Brave or Chrome with the browser's own registered command (`--single-argument`, so a link can never become a browser option). Only `http` and `https` links are passed on. The switched-on browser is kept in `%LOCALAPPDATA%\AutomaticBrowserSwitcher\choice.txt`, so a switch only rewrites that file.

**Until it is set up**, `Switch-Browser.ps1` opens the browser's page in Windows Settings, makes that window transparent and click-through, presses **Set default** for you and closes it.

**Browsers won't ask to be default.** Each browser's own policy for your user, under `HKCU\Software\Policies`. Windows normally lets only administrators write there, so it runs elevated once. What it added is listed in `policies-set.txt`, and only that is removed on uninstall.

The installer:

- copies `SwitchBrowser.exe`, `Switch-Browser.ps1`, `Update.ps1`, `Banner.ps1`, the public update keys, the license and the terms to `%LOCALAPPDATA%\Programs\AutomaticBrowserSwitcher\`
- creates **Switch Browser** on the desktop and in the Start menu, and **Switch Browser Settings** in the Start menu, and points an existing taskbar pin at the new program
- registers fast switching and presses **Set default** for Switch Browser in Windows Settings, unseen (an update from 1.x shows **What's new** instead, with one **Set up** button)
- draws the two icons into `%LOCALAPPDATA%\AutomaticBrowserSwitcher\`

After a switch, the script points the shortcuts and taskbar pin at the icon for the new default, redrawing it only if needed.

## Troubleshooting

| Problem | What to do |
|---|---|
| "Brave / Google Chrome is not installed for all users" | Install that browser for all users, then run the installer again. |
| "Browser not switched. Could not find the 'Set default' button" | Check that your display language is English. A Windows update may also have changed the Settings page. |
| No **Pin to taskbar** in the menu | Drag the desktop icon onto the taskbar. |
| A click on the taskbar icon does nothing, or starts late | Known issue. If nothing drops from the top after a few seconds, click again. |

## Privacy

No account, analytics or tracking. With fast switching, links pass through Switch Browser to your browser; they are never saved, logged or sent. The only internet use is the update check with GitHub. Details and terms: [setup/TERMS.txt](setup/TERMS.txt).

## Uninstall

Unpin the taskbar icon first. Then open **Settings** > **Apps** > **Installed apps**, find **Automatic Browser Switcher** and uninstall it. Windows asks for administrator permission once, to remove the browser policies. If Switch Browser is your default browser, the switched-on browser is made the default again first.

## Build the installer

Install [Inno Setup 6](https://jrsoftware.org/isinfo.php). Run `src\build.ps1` (it builds `dist\SwitchBrowser.exe` and checks that its version matches the setup's), then `ISCC.exe installer.iss`. The EXE is written to `dist\`. Tests are in `tests\`. The setup program's own artwork is in `setup\`; `setup\Make-Art.ps1` redraws the pictures. `setup\app.ico` is a copy of the icon the app draws when Brave is the default. `ISCC.exe /DPreview installer.iss` builds a setup for looking at the pages, which touches no pins, shortcuts or settings; never publish that one.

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

<p align="center"><img src="docs/stripe.svg" width="100%" height="6" alt=""></p>

## Disclaimer

> [!WARNING]
> Automatic Browser Switcher is a free personal project, shared as is. You install and use it at your own risk, and by installing it you accept the [terms](setup/TERMS.txt) shown in the setup. I am not liable for any damage, data loss, lost work or other problem that comes from installing, using, updating or uninstalling it. That includes the changes it makes to your default browser, your browsers' policies and your shortcuts. It is not made, endorsed or supported by Brave, Google or Microsoft.

## License

[MIT](LICENSE). You may use, copy, change and share this software, including commercially, as long as you keep the copyright and license notice. It comes with no warranty.

This project is not affiliated with Brave, Google or Microsoft. Brave and Chrome names and logos are trademarks of their owners.
