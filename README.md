# Automatic Browser Switcher

One taskbar click toggles the Windows 11 default browser between **Brave** and **Google Chrome**.

The script opens the browser's page in Windows Settings, presses **Set default**, closes the window and shows a short notice. It needs no third-party tools. If the current default is any other browser, a click sets Brave.

Tested on Windows 11 Pro, build 26200, with an English display language. It looks for a window titled `Settings`, so other display languages need that name changed. A Windows update that changes the Settings page could break it.

## Requirements

Windows 11 with both Brave and Google Chrome installed for all users (the usual install under `Program Files`). A browser installed for one user only is not supported.

## Setup

1. Save `Switch-Browser.ps1` to `%USERPROFILE%\BrowserSwitch\`.
2. Run this in PowerShell to create the desktop shortcut:

```powershell
$dir = "$env:USERPROFILE\BrowserSwitch"
$path = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Switch Browser.lnk'
$lnk = (New-Object -ComObject WScript.Shell).CreateShortcut($path)
$lnk.TargetPath = "$env:SystemRoot\System32\conhost.exe"
$lnk.Arguments = "--headless `"$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe`" -NoProfile -ExecutionPolicy RemoteSigned -File `"$dir\Switch-Browser.ps1`""
$lnk.IconLocation = "$env:SystemRoot\System32\shell32.dll,238"
$lnk.Save()
```

3. Right-click **Switch Browser** on the desktop, then choose **Show more options** > **Pin to taskbar**.

If you downloaded the script and Windows blocks it, read it first, then run `Unblock-File "$env:USERPROFILE\BrowserSwitch\Switch-Browser.ps1"`.

## License

[MIT](LICENSE)
