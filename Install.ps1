# Installs Switch Browser for the current user and creates its shortcuts.
# The parameters exist so the installer can be tested without touching real folders.
param(
    [string]$InstallDir   = "$env:LOCALAPPDATA\Programs\AutomaticBrowserSwitcher",
    [string]$DesktopDir   = [Environment]::GetFolderPath('Desktop'),
    [string]$StartMenuDir = [Environment]::GetFolderPath('Programs'),
    [string]$PinDir       = "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar",
    [switch]$Quiet
)
$ErrorActionPreference = 'Stop'

try {
    foreach ($browser in 'Brave', 'Google Chrome') {
        if (-not (Test-Path "HKLM:\SOFTWARE\Clients\StartMenuInternet\$browser")) {
            throw "$browser is not installed for all users. Install it, then run Install.cmd again."
        }
    }

    $source = Join-Path $PSScriptRoot 'Switch-Browser.ps1'
    $target = Join-Path $InstallDir 'Switch-Browser.ps1'
    $null = New-Item -ItemType Directory -Force $InstallDir
    # Nothing to copy if the installer is being run from the install folder itself.
    if ([IO.Path]::GetFullPath($source) -ne [IO.Path]::GetFullPath($target)) {
        Copy-Item $source $target -Force
    }
    # Remove the "downloaded from the internet" mark so the shortcut can run the script.
    Unblock-File $target

    $shell = New-Object -ComObject WScript.Shell
    foreach ($folder in $DesktopDir, $StartMenuDir) {
        $lnk = $shell.CreateShortcut((Join-Path $folder 'Switch Browser.lnk'))
        $lnk.TargetPath = "$env:SystemRoot\System32\conhost.exe"
        $lnk.Arguments = "--headless `"$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe`" -NoProfile -ExecutionPolicy RemoteSigned -File `"$target`""
        $lnk.IconLocation = "$env:SystemRoot\System32\shell32.dll,238"
        $lnk.Description = 'Toggle default browser: Brave / Chrome'
        $lnk.Save()
    }
    Write-Host "Installed to $InstallDir"

    # Windows keeps its own copy of a pinned shortcut, which may still run an old location.
    $oldPin = Get-ChildItem $PinDir -Filter *.lnk -ErrorAction SilentlyContinue | Where-Object {
        $arguments = $shell.CreateShortcut($_.FullName).Arguments
        $arguments -like '*Switch-Browser.ps1*' -and $arguments.IndexOf($target, [StringComparison]::OrdinalIgnoreCase) -lt 0
    }
    $oldPinNote = ''
    if ($oldPin) {
        $oldPinNote = "Your taskbar icon still runs an older copy. Right-click it, choose 'Unpin from taskbar', then pin the new one.`n`n"
        Write-Host $oldPinNote.Trim() -ForegroundColor Yellow
    }

    if (-not $Quiet) {
        $message = "Switch Browser is installed.`n`n${oldPinNote}Pin it to the taskbar for one-click access?`n`n" +
                   "Click Yes to highlight the icon on your desktop. Then right-click it, choose " +
                   "'Show more options', then 'Pin to taskbar'."
        # 4 = Yes/No buttons, 32 = question icon, 6 = the user clicked Yes
        if ($shell.Popup($message, 0, 'Switch Browser', 4 + 32) -eq 6) {
            Start-Process explorer.exe "/select,`"$(Join-Path $DesktopDir 'Switch Browser.lnk')`""
        }
    }
}
catch {
    Write-Host "Not installed. $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
