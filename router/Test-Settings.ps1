# Tests the Settings window and the notifications' gear buttons through Windows' accessibility
# interface and window messages: the mouse is never moved. EXPERIMENT - never release from this branch.
# Settings are put back as they were. Nothing is switched.
#   -Policies  also turns "Stop browsers asking" off and on again (needs it to be on; may ask for admin twice)
param([switch]$Policies, [string]$Exe = (Join-Path (Split-Path $PSScriptRoot) 'dist\SwitchRouter.exe'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class SettingsTest {
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
'@
$null = [SettingsTest]::SetProcessDPIAware()
$A = [System.Windows.Automation.AutomationElement]
$data = "$env:LOCALAPPDATA\AutomaticBrowserSwitcherRouterTest"
$settingsFile = "$data\settings.txt"
$before = if (Test-Path $settingsFile) { Get-Content $settingsFile } else { $null }
$results = New-Object Collections.ArrayList
function Check($name, $ok, $detail) { $mark = if ($ok) { 'ok' } else { 'WRONG' }; $null = $results.Add($name.PadRight(48) + " $mark  $detail") }

function Open-Settings {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process $Exe '--settings' -PassThru
    while ($p.MainWindowHandle -eq 0 -and $clock.Elapsed.TotalSeconds -lt 15) { Start-Sleep -Milliseconds 50; $p.Refresh() }
    $script:openMs = $clock.ElapsedMilliseconds
    Start-Sleep -Milliseconds 600
    $p
}
function Find($root, $name) {
    $c = New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $name)
    $root.FindFirst('Descendants', $c)
}
function Wait-Settings-Process([int]$Seconds = 6) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while ($clock.Elapsed.TotalSeconds -lt $Seconds) {
        $s = Get-CimInstance Win32_Process -Filter "Name='SwitchRouter.exe'" | Where-Object CommandLine -like '*--settings*'
        if ($s) { return $s }
        Start-Sleep -Milliseconds 200
    }
}
function Close-Settings-Process {
    Get-CimInstance Win32_Process -Filter "Name='SwitchRouter.exe'" | Where-Object CommandLine -like '*--settings*' |
        ForEach-Object { $q = Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue; if ($q) { $null = [SettingsTest]::PostMessageW($q.MainWindowHandle, 0x10, [IntPtr]::Zero, [IntPtr]::Zero); $null = $q.WaitForExit(5000) } }
}

try {
    Close-Settings-Process
    $p = Open-Settings
    Check 'Settings window opens' ($p.MainWindowHandle -ne 0) "after $openMs ms"
    $p.Refresh()
    Check 'Memory while open' $true ("{0} MB (own {1} MB)" -f [math]::Round($p.WorkingSet64 / 1MB), [math]::Round($p.PrivateMemorySize64 / 1MB))
    $root = $A::FromHandle($p.MainWindowHandle)

    # Each choice is saved the moment it is picked.
    foreach ($case in @(@('Rich', 'style=rich'), @('Auto', 'style=auto'), @('Light', 'style=light'), @('Top right', 'position=right'),
                        @('Top centre', 'position=center'), @('8 s', 'seconds=8'), @('3 s', 'seconds=3'), @('5 s', 'seconds=5'))) {
        $item = Find $root $case[0]
        $item.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
        Start-Sleep -Milliseconds 200
        $saved = (Get-Content $settingsFile -ErrorAction SilentlyContinue) -contains $case[1]
        Check "Pick '$($case[0])'" $saved "settings.txt has $($case[1]): $saved"
    }
    $windows = Find $root 'Windows'
    Check "'Windows' style shown as coming next" (-not $windows.Current.IsEnabled) "enabled: $($windows.Current.IsEnabled)"

    # Check now: asks GitHub for the latest version number.
    (Find $root 'Check now').GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    $clock = [Diagnostics.Stopwatch]::StartNew(); $note = $null
    while ($clock.Elapsed.TotalSeconds -lt 20) {
        $note = @($root.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name } |
            Where-Object { $_ -match 'Up to date|is available|Could not|Latest is' }) | Select-Object -First 1
        if ($note) { break }
        Start-Sleep -Milliseconds 200
    }
    Check 'Check now' ([bool]$note) "$note ($([math]::Round($clock.Elapsed.TotalSeconds, 1)) s)"

    if ($Policies) {
        $toggles = @($root.FindAll('Descendants', (New-Object System.Windows.Automation.PropertyCondition($A::ControlTypeProperty, [System.Windows.Automation.ControlType]::CheckBox))))
        $quiet = $toggles[1].GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
        $key = 'HKCU:\Software\Policies\BraveSoftware\Brave'
        if ($quiet.Current.ToggleState -ne 'On') { Check 'Policies test' $false 'needs "Stop browsers asking" to be on first' }
        else {
            $quiet.Toggle(); Start-Sleep 2
            $off = -not ((Get-ItemProperty $key -ErrorAction SilentlyContinue).PSObject.Properties.Name -contains 'DefaultBrowserSettingEnabled')
            Check 'Stop browsers asking: off' ($off -and -not (Test-Path "$data\policies-set.txt")) "Brave policy gone: $off"
            $quiet.Toggle(); Start-Sleep 2
            $on = (Get-ItemProperty $key -ErrorAction SilentlyContinue).DefaultBrowserSettingEnabled -eq 0
            Check 'Stop browsers asking: on again' ($on -and (Test-Path "$data\policies-set.txt")) "Brave policy back: $on"
        }
    }
    $root.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition($A::AutomationIdProperty, 'CloseButton'))).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    Check 'Close button' ($p.WaitForExit(5000)) "exit $($p.ExitCode)"

    # The gears. They open Settings only when not measuring, so ROUTER_TRACE must be unset.
    Remove-Item Env:\ROUTER_TRACE -ErrorAction SilentlyContinue
    $scale = ([System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)).DpiX / 96
    foreach ($style in 'light', 'rich') {
        Close-Settings-Process
        Set-Content $settingsFile @("style=$style", 'position=center', 'seconds=5')
        $n = Start-Process $Exe "--preview-$style" -PassThru
        Start-Sleep -Milliseconds $(if ($style -eq 'rich') { 2200 } else { 900 })
        # Light: gear centre at (269, 34). Rich: preview shows the chosen browser, so the gear is at the right end.
        $x, $y = if ($style -eq 'light') { 269, 34 } else { 287, 32 }
        $at = [IntPtr]((([int]($y * $scale)) -shl 16) -bor [int]($x * $scale))
        if ($style -eq 'light') {
            # The Light card is a plain window: a click message is what Windows would send it.
            $null = [SettingsTest]::PostMessageW($n.MainWindowHandle, 0x202, [IntPtr]::Zero, $at)
        } else {
            # The Rich gear is a real button: pressed through the accessibility interface.
            $card = [System.Windows.Automation.AutomationElement]::RootElement.FindFirst('Children', (New-Object System.Windows.Automation.PropertyCondition($A::ProcessIdProperty, $n.Id)))
            $gearButton = if ($card) { Find $card 'Settings' }
            if ($gearButton) { $gearButton.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() }
        }
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $closed = $n.WaitForExit(3000)
        $opened = [bool](Wait-Settings-Process)
        Check "Gear on the $style notification" ($closed -and $opened) ("notification closed after {0:0.0} s; Settings opened: {1}" -f $clock.Elapsed.TotalSeconds, $opened)
        Close-Settings-Process
    }

    # A click anywhere else on the card opens Settings too (the words, left of centre). Light only: WPF reads the
    # real mouse, so Rich has to be clicked by hand.
    foreach ($style in @('light')) {
        Close-Settings-Process
        Set-Content $settingsFile @("style=$style", 'position=center', 'seconds=5')
        $n = Start-Process $Exe "--preview-$style" -PassThru
        Start-Sleep -Milliseconds $(if ($style -eq 'rich') { 2200 } else { 900 })
        $x, $y = if ($style -eq 'light') { 120, 34 } else { 150, 32 }
        $at = [IntPtr]((([int]($y * $scale)) -shl 16) -bor [int]($x * $scale))
        $null = [SettingsTest]::PostMessageW($n.MainWindowHandle, 0x201, [IntPtr]1, $at)
        $null = [SettingsTest]::PostMessageW($n.MainWindowHandle, 0x202, [IntPtr]::Zero, $at)
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $closed = $n.WaitForExit(3000)
        $opened = [bool](Wait-Settings-Process)
        Check "Click on the $style notification" ($closed -and $opened) ("notification closed after {0:0.0} s; Settings opened: {1}" -f $clock.Elapsed.TotalSeconds, $opened)
        Close-Settings-Process
    }
}
finally {
    Close-Settings-Process
    if ($before) { Set-Content $settingsFile $before } else { Remove-Item $settingsFile -ErrorAction SilentlyContinue }
    $results
}
"settings put back: $(if ($before) { $before -join ', ' } else { 'none (defaults)' })"
