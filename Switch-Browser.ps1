# Toggles the Windows default browser between Brave and Google Chrome
# by pressing "Set default" on the browser's page in Windows Settings.
$ErrorActionPreference = 'Stop'
$shell = New-Object -ComObject WScript.Shell

function Get-DefaultProgId {
    $base = 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https'
    # Newer Windows 11 builds record the default in UserChoiceLatest; older ones in UserChoice.
    $latest = Get-ItemProperty "$base\UserChoiceLatest\ProgId" -ErrorAction SilentlyContinue
    if ($latest) { return $latest.ProgId }
    (Get-ItemProperty "$base\UserChoice").ProgId
}

try {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes

    if ((Get-DefaultProgId) -like 'Brave*') { $name = 'Google Chrome'; $progId = 'Chrome*' }
    else                                    { $name = 'Brave';         $progId = 'Brave*' }

    Start-Process ('ms-settings:defaultapps?registeredAppMachine=' + [uri]::EscapeDataString($name))

    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $byTitle = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Settings')
    $byId = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::AutomationIdProperty, 'SystemSettings_DefaultApps_DefaultBrowserWithPinToStartAndTaskbarAction_Button')

    # Wait until the button for the wanted browser (not a previously open page) appears.
    $window = $null; $button = $null
    for ($i = 0; $i -lt 40 -and -not $button; $i++) {
        Start-Sleep -Milliseconds 250
        $window = $root.FindFirst('Children', $byTitle)
        if ($window) {
            $found = $window.FindFirst('Descendants', $byId)
            if ($found -and $found.Current.Name -like "*$name*" -and $found.Current.IsEnabled) { $button = $found }
        }
    }
    if (-not $button) { throw "Could not find the 'Set default' button for $name." }

    $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()

    for ($i = 0; $i -lt 20 -and (Get-DefaultProgId) -notlike $progId; $i++) { Start-Sleep -Milliseconds 250 }
    if ((Get-DefaultProgId) -notlike $progId) { throw "Pressed the button, but the default did not change to $name." }

    $window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close()
    $null = $shell.Popup("Default is now $name", 2, 'Switch Browser', 64)
}
catch {
    $null = $shell.Popup("Not switched. $($_.Exception.Message)", 0, 'Switch Browser', 48)
    exit 1
}
