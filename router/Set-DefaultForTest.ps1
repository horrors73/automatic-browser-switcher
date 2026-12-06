# Testing helper: makes Router, Brave or Chrome the Windows default by pressing
# "Set default" in Settings, as the app does. EXPERIMENT - never release from this branch.
param([Parameter(Mandatory)][ValidateSet('Router', 'Brave', 'Chrome')][string]$Target)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$keys = 'https', 'http' | ForEach-Object { "HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\$_\UserChoiceLatest\ProgId" }
$want = @{ Router = 'AutomaticBrowserSwitcherRouterTest.Link'; Brave = 'BraveHTML'; Chrome = 'ChromeHTML' }[$Target]
$page = @{
    Router = 'ms-settings:defaultapps?registeredAppUser=AutomaticBrowserSwitcherRouterTest'
    Brave  = 'ms-settings:defaultapps?registeredAppMachine=Brave'
    Chrome = 'ms-settings:defaultapps?registeredAppMachine=Google%20Chrome' }[$Target]
$label = @{ Router = 'router test'; Brave = 'Brave'; Chrome = 'Chrome' }[$Target]
# The default only counts when both https and http links go to the target.
function Get-Default {
    $values = @($keys | ForEach-Object { (Get-ItemProperty $_ -ErrorAction SilentlyContinue).ProgId } | Select-Object -Unique)
    if ($values.Count -eq 1) { $values[0] } else { "mixed: $($values -join ' / ')" }
}
if ((Get-Default) -eq $want) { "already default: $want"; return }

$windowClass = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ClassNameProperty, 'ApplicationFrameWindow')
$windowName = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Settings')
$root = [System.Windows.Automation.AutomationElement]::RootElement
# A Settings window on screen, not just the Settings process (it stays in the background).
function Find-SettingsWindow { $root.FindFirst('Children', (New-Object System.Windows.Automation.AndCondition($windowClass, $windowName))) }
$settingsWasOpen = [bool](Find-SettingsWindow)
Start-Process $page
$clock = [Diagnostics.Stopwatch]::StartNew()
$button = $null
while (-not $button -and $clock.Elapsed.TotalSeconds -lt 20) {
    Start-Sleep -Milliseconds 300
    $settings = Find-SettingsWindow
    if (-not $settings) { continue }
    $all = $settings.FindAll('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))
    $button = $all | Where-Object { $_.Current.AutomationId -like '*DefaultBrowser*Button' -and $_.Current.Name -like "*$label*" -and $_.Current.IsEnabled } | Select-Object -First 1
}
if (-not $button) { throw "No 'Set default' button found for $Target." }
$pattern = $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
$press = [Delegate]::CreateDelegate([Action], $pattern, $pattern.GetType().GetMethod('Invoke'))
$null = [System.Threading.Tasks.Task]::Run([Action]$press)
$clock.Restart()
while ((Get-Default) -ne $want -and $clock.Elapsed.TotalSeconds -lt 10) { Start-Sleep -Milliseconds 200 }
# Close Settings only if this helper opened it.
if (-not $settingsWasOpen) {
    $window = Find-SettingsWindow
    if ($window) { $window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close() }
}
else { 'Settings was already open, so it was left open.' }
if ((Get-Default) -ne $want) { throw "Pressed the button, but the default is $(Get-Default)." }
"default is now $want"
