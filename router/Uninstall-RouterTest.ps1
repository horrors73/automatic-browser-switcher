# Removes the experimental link router. EXPERIMENT - never release from this branch.
# It first makes sure the router is no longer the default browser, so links never break.
#   -RestoreTo Brave|Chrome  presses "Set default" for that browser for you.
param([ValidateSet('Brave', 'Chrome')][string]$RestoreTo)
$ErrorActionPreference = 'Stop'
$folder = "$env:LOCALAPPDATA\Programs\AutomaticBrowserSwitcherRouterTest"
$data = "$env:LOCALAPPDATA\AutomaticBrowserSwitcherRouterTest"
$exe = "$folder\SwitchRouter.exe"
$key = 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoiceLatest\ProgId'
$routerId = 'AutomaticBrowserSwitcherRouterTest.Link'
function Get-Default { (Get-ItemProperty $key -ErrorAction SilentlyContinue).ProgId }

if ((Get-Default) -eq $routerId) {
    if ($RestoreTo) { & "$PSScriptRoot\Set-DefaultForTest.ps1" -Target $RestoreTo }
    else {
        'The router is still your default browser. Settings opens on Brave: press "Set default" (or pick Chrome).'
        Start-Process 'ms-settings:defaultapps?registeredAppMachine=Brave'
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while ((Get-Default) -eq $routerId -and $clock.Elapsed.TotalMinutes -lt 3) { Start-Sleep 1 }
    }
}
if ((Get-Default) -eq $routerId) { throw 'The router is still the default browser, so nothing was removed. Run this again.' }

if (Test-Path $exe) {
    $p = Start-Process $exe -ArgumentList '--unregister' -PassThru -Wait
    if ($p.ExitCode -ne 0) { throw 'unregistering failed' }
}
$shell = New-Object -ComObject WScript.Shell
$places = [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')
Get-ChildItem $places -Filter *.lnk -ErrorAction SilentlyContinue |
    Where-Object { $shell.CreateShortcut($_.FullName).TargetPath -eq $exe } | Remove-Item
Remove-Item $folder, $data -Recurse -Force -ErrorAction SilentlyContinue
"Removed. Default browser: $(Get-Default). If you pinned the router test to the taskbar, unpin it."
