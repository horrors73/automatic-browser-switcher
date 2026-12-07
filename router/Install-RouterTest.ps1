# Installs the experimental link router for this Windows user, for testing only.
# EXPERIMENT - never release from this branch. Undo with Uninstall-RouterTest.ps1.
# It does not touch the installed Automatic Browser Switcher, its pin or its files.
#   -MakeDefault    presses "Set default" in Settings for you (otherwise you press it).
#   -QuietBrowsers  stops Brave, Chrome, Edge and Firefox asking to be the default, with
#                   each one's policy for this user (Firefox: DontCheckDefaultBrowser). Usually needs
#                   admin: Windows asks once. Brave, Chrome and Edge show "Managed by your organization".
#                   Uninstall-RouterTest.ps1 undoes it.
param([switch]$MakeDefault, [switch]$QuietBrowsers)
$ErrorActionPreference = 'Stop'
$folder = "$env:LOCALAPPDATA\Programs\AutomaticBrowserSwitcherRouterTest"
$data = "$env:LOCALAPPDATA\AutomaticBrowserSwitcherRouterTest"
$exe = "$folder\SwitchRouter.exe"
$key = 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoiceLatest\ProgId'
$routerId = 'AutomaticBrowserSwitcherRouterTest.Link'

# Runs Set-QuietBrowsers.ps1 for this user: directly if this account may write policies,
# otherwise elevated (Windows asks for permission once).
function Invoke-QuietBrowsers([switch]$Undo) {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\Set-QuietBrowsers.ps1`"", '-Sid', $sid, '-Record', "`"$data\policies-set.txt`"")
    if ($Undo) { $argList += '-Undo' }
    $writable = try { $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Policies', $true); [bool]$k } catch { $false } finally { if ($k) { $k.Close() } }
    if ($writable) {
        & "$PSScriptRoot\Set-QuietBrowsers.ps1" -Sid $sid -Record "$data\policies-set.txt" -Undo:$Undo
        return
    }
    'Windows lets only administrators change browser policies, so it asks for permission now.'
    try { $p = Start-Process powershell.exe -Verb RunAs -ArgumentList $argList -Wait -PassThru -WindowStyle Hidden }
    catch { throw 'Permission was not given, so the browser policies were not changed.' }
    if ($p.ExitCode -ne 0) { throw "Changing the browser policies failed (exit $($p.ExitCode))." }
}
# Policies first: if they cannot be set, nothing else is installed.
if ($QuietBrowsers) {
    $newData = -not (Test-Path $data)
    $null = New-Item -ItemType Directory -Force $data
    try { Invoke-QuietBrowsers } catch { if ($newData -and -not (Test-Path "$data\policies-set.txt")) { Remove-Item $data -Recurse }; throw }
    'Restart Brave and Chrome for this to take effect. They will show "Managed by your organization".'
}
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\build.ps1"
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
if (Get-Process SwitchRouter -ErrorAction SilentlyContinue) { throw 'The router is running; wait a few seconds and try again.' }
$null = New-Item -ItemType Directory -Force $folder, $data
Copy-Item (Join-Path (Split-Path $PSScriptRoot) 'dist\SwitchRouter.exe') $exe -Force

# Start with links going to the browser that is the default now.
$default = (Get-ItemProperty $key -ErrorAction SilentlyContinue).ProgId
if ($default -ne $routerId -or -not (Test-Path "$data\choice.txt")) {
    $start = if ($default -like 'Chrome*') { 'Google Chrome' } else { 'Brave' }
    Set-Content "$data\choice.txt" $start -NoNewline
}
$p = Start-Process $exe -ArgumentList '--register' -PassThru -Wait
if ($p.ExitCode -ne 0) { throw 'registering failed' }

# A desktop shortcut that switches. Its icon shows where links go (the app's own icons).
$choice = Get-Content "$data\choice.txt"
$icon = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher\default-is-$(if ($choice -eq 'Brave') { 'brave' } else { 'chrome' }).ico"
$shell = New-Object -ComObject WScript.Shell
$link = $shell.CreateShortcut("$([Environment]::GetFolderPath('Desktop'))\Switch Browser (router test).lnk")
$link.TargetPath = $exe
$link.Arguments = '--toggle'
$link.IconLocation = if (Test-Path $icon) { "$icon,0" } else { "$exe,0" }
$link.Description = 'Experiment: switch where links open (Brave / Chrome)'
$link.Save()
# Settings, from the Start menu (also opened by the notification's gear).
$settingsLink = $shell.CreateShortcut("$([Environment]::GetFolderPath('Programs'))\Switch Browser settings (router test).lnk")
$settingsLink.TargetPath = $exe
$settingsLink.Arguments = '--settings'
$settingsLink.IconLocation = "$exe,0"
$settingsLink.Description = 'Experiment: settings for the router test'
$settingsLink.Save()
"Installed. Links will go to: $choice"
'While the router is the default, do not use the normal Switch Browser button: it would make Brave or Chrome the default again.'

if ($MakeDefault) { & "$PSScriptRoot\Set-DefaultForTest.ps1" -Target Router; return }
'Last step: Settings opens on "Switch Browser (router test)". Press "Set default".'
Start-Process 'ms-settings:defaultapps?registeredAppUser=AutomaticBrowserSwitcherRouterTest'
