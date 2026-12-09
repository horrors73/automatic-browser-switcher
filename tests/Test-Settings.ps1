# Tests the Settings window and the notifications' gear buttons through Windows' accessibility
# interface and window messages: the mouse is never moved. EXPERIMENT - never release from this branch.
# Settings are put back as they were. Nothing is switched, registered or set up: the Set up
# buttons are only checked, never pressed.
param([string]$Exe = (Join-Path (Split-Path $PSScriptRoot) 'dist\SwitchBrowser.exe'))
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
$data = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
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
        $s = Get-CimInstance Win32_Process -Filter "Name='SwitchBrowser.exe'" | Where-Object CommandLine -like '*--settings*'
        if ($s) { return $s }
        Start-Sleep -Milliseconds 200
    }
}
function Close-Settings-Process {
    Get-CimInstance Win32_Process -Filter "Name='SwitchBrowser.exe'" | Where-Object CommandLine -like '*--settings*' |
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
    Check "No 'Windows' style" (-not (Find $root 'Windows')) 'hidden for 2.0'
    # The Set up buttons can be pressed only for what is not set up yet (greyed out after).
    $fastOn = (& $Exe --status | Out-String) -match 'default: True'
    $fastButton = Find $root 'Set up fast switching'
    Check 'Fast switching: Set up greyed once set up' ($fastButton.Current.IsEnabled -ne $fastOn) "set up: $fastOn, button enabled: $($fastButton.Current.IsEnabled)"
    $quietOn = Test-Path "$data\policies-set.txt"
    $quietButton = Find $root "Set up: browsers won't ask to be default"
    Check "Browsers won't ask: Set up greyed once set up" ($quietButton.Current.IsEnabled -ne $quietOn) "set up: $quietOn, button enabled: $($quietButton.Current.IsEnabled)"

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

    # The installed version, or the program's own when it is not installed.
    $versionText = @($root.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name } | Where-Object { $_ -match '^Version \d' }) | Select-Object -First 1
    Check 'Version shown' ([bool]$versionText) "$versionText"
    $root.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition($A::AutomationIdProperty, 'CloseButton'))).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    Check 'Close button' ($p.WaitForExit(5000)) "exit $($p.ExitCode)"

    # What's new: opens when asked, Later closes it and marks it seen, then it no longer opens by itself.
    Close-Settings-Process
    $w = Start-Process $Exe '--whats-new show' -PassThru
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while ($w.MainWindowHandle -eq 0 -and $clock.Elapsed.TotalSeconds -lt 15) { Start-Sleep -Milliseconds 50; $w.Refresh() }
    Check "What's new opens" ($w.MainWindowHandle -ne 0) "after $($clock.ElapsedMilliseconds) ms"
    Start-Sleep -Milliseconds 600
    $wRoot = $A::FromHandle($w.MainWindowHandle)
    $byId = { param($id) $wRoot.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition($A::AutomationIdProperty, $id))) }
    $setUp = & $byId 'SetUpButton'; $other = & $byId 'LaterButton'
    $allSet = $fastOn -and $quietOn
    $buttonsRight = if ($allSet) { -not $setUp.Current.IsEnabled -and $other.Current.Name -eq 'Close' } else { $setUp.Current.IsEnabled -and $other.Current.Name -eq 'Later' }
    Check "What's new buttons" $buttonsRight "all set up: $allSet; Set up enabled: $($setUp.Current.IsEnabled); other: $($other.Current.Name)"
    $other.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    $closed = $w.WaitForExit(5000)
    $builtVersion = [regex]::Match((Get-Content "$PSScriptRoot\..\src\SwitchBrowser.cs" -Raw), 'Version = "([\d.]+)"').Groups[1].Value
    $seen = (Get-Content $settingsFile -ErrorAction SilentlyContinue) -contains ('seen=' + $builtVersion)
    Check "What's new: Later closes and marks seen" ($closed -and $seen) "closed: $closed, seen: $seen"
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $again = Start-Process $Exe '--whats-new' -PassThru
    $ended = $again.WaitForExit(5000)
    Check "What's new: not shown again" ($ended -and $clock.ElapsedMilliseconds -lt 1500) "ended after $($clock.ElapsedMilliseconds) ms without a window"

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
