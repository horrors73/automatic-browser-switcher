# Installs the experimental link router for this Windows user, for testing only.
# EXPERIMENT - never release from this branch. Undo with Uninstall-RouterTest.ps1.
# It does not touch the installed Automatic Browser Switcher, its pin or its files.
#   -MakeDefault    presses "Set default" in Settings for you (otherwise you press it).
#   -QuietBrowsers  stops Brave, Chrome, Edge and Firefox asking to be the default, with
#                   each one's per-user policy (Firefox: DontCheckDefaultBrowser). Brave, Chrome and Edge show
#                   "Managed by your organization". Uninstall-RouterTest.ps1 undoes it.
param([switch]$MakeDefault, [switch]$QuietBrowsers)
$ErrorActionPreference = 'Stop'
$folder = "$env:LOCALAPPDATA\Programs\AutomaticBrowserSwitcherRouterTest"
$data = "$env:LOCALAPPDATA\AutomaticBrowserSwitcherRouterTest"
$exe = "$folder\SwitchRouter.exe"
$key = 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoiceLatest\ProgId'
$routerId = 'AutomaticBrowserSwitcherRouterTest.Link'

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
if ($QuietBrowsers) {
    # Only values this script creates are recorded, so that uninstalling removes exactly those.
    $record = "$data\policies-set.txt"
    # Each browser's own per-user policy. Edge uses the same name as Chrome; Firefox its own.
    $policies = @(
        @('HKCU:\Software\Policies\Google\Chrome', 'DefaultBrowserSettingEnabled', 0),
        @('HKCU:\Software\Policies\BraveSoftware\Brave', 'DefaultBrowserSettingEnabled', 0),
        @('HKCU:\Software\Policies\Microsoft\Edge', 'DefaultBrowserSettingEnabled', 0),
        @('HKCU:\Software\Policies\Mozilla\Firefox', 'DontCheckDefaultBrowser', 1))
    foreach ($p in $policies) {
        $policy, $name, $value = $p
        $createdKey = -not (Test-Path $policy)
        if ((Get-ItemProperty $policy -ErrorAction SilentlyContinue).PSObject.Properties.Name -contains $name) {
            "$policy already has $name; left as it is."
            continue
        }
        if ($createdKey) { $null = New-Item $policy -Force }
        New-ItemProperty $policy -Name $name -Value $value -PropertyType DWord | Out-Null
        Add-Content $record "$policy|$name|$createdKey"
    }
    'Brave, Chrome, Edge and Firefox stop asking to be the default after you restart them. Brave, Chrome and Edge show "Managed by your organization".'
}
"Installed. Links will go to: $choice"
'While the router is the default, do not use the normal Switch Browser button: it would make Brave or Chrome the default again.'

if ($MakeDefault) { & "$PSScriptRoot\Set-DefaultForTest.ps1" -Target Router; return }
'Last step: Settings opens on "Switch Browser (router test)". Press "Set default".'
Start-Process 'ms-settings:defaultapps?registeredAppUser=AutomaticBrowserSwitcherRouterTest'
