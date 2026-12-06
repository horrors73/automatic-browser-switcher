# Testing helper: makes Router, Brave or Chrome the Windows default by pressing
# "Set default" in Settings, as the app does. EXPERIMENT - never release from this branch.
param([Parameter(Mandatory)][ValidateSet('Router', 'Brave', 'Chrome')][string]$Target)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$key = 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoiceLatest\ProgId'
$want = @{ Router = 'AutomaticBrowserSwitcherRouterTest.Link'; Brave = 'BraveHTML'; Chrome = 'ChromeHTML' }[$Target]
$page = @{
    Router = 'ms-settings:defaultapps?registeredAppUser=AutomaticBrowserSwitcherRouterTest'
    Brave  = 'ms-settings:defaultapps?registeredAppMachine=Brave'
    Chrome = 'ms-settings:defaultapps?registeredAppMachine=Google%20Chrome' }[$Target]
$label = @{ Router = 'router test'; Brave = 'Brave'; Chrome = 'Chrome' }[$Target]
function Get-Default { (Get-ItemProperty $key -ErrorAction SilentlyContinue).ProgId }
if ((Get-Default) -eq $want) { "already default: $want"; return }

Start-Process $page
$root = [System.Windows.Automation.AutomationElement]::RootElement
$clock = [Diagnostics.Stopwatch]::StartNew()
$button = $null
while (-not $button -and $clock.Elapsed.TotalSeconds -lt 20) {
    Start-Sleep -Milliseconds 300
    $settings = $root.FindFirst('Children', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Settings')))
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
Get-Process SystemSettings -ErrorAction SilentlyContinue | ForEach-Object { $null = $_.CloseMainWindow() }
if ((Get-Default) -ne $want) { throw "Pressed the button, but the default is $(Get-Default)." }
"default is now $want"
