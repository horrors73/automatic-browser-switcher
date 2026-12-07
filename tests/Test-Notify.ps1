# Measures the Rich and Light notifications side by side. It only shows previews: nothing is
# switched, registered or installed, and no browser is touched.
# EXPERIMENT - never release from this branch.
#   -Rounds  how many of each (default 5), shown alternately.
param([int]$Rounds = 5, [string]$Exe = (Join-Path (Split-Path $PSScriptRoot) 'dist\SwitchBrowser.exe'))
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Exe)) { throw "Build first: $Exe not found (router\build.ps1)." }
$cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1)
"PC: $($cpu.Name.Trim()), $($cpu.NumberOfCores) cores / $($cpu.NumberOfLogicalProcessors) threads"
"Each notification appears on screen briefly: Light at the top right, Rich at the top centre."

$rows = foreach ($round in 1..$Rounds) {
    foreach ($style in 'rich', 'light') {
        $trace = Join-Path $env:TEMP "notify-trace-$([guid]::NewGuid().ToString('N')).txt"
        $env:ROUTER_TRACE = $trace
        $launched = [DateTime]::UtcNow.Ticks
        $p = Start-Process $Exe "--preview-$style" -PassThru
        $peakWS = 0; $peakPrivate = 0; $cpuTime = [TimeSpan]::Zero
        while (-not $p.HasExited) {
            try {
                $p.Refresh()
                if ($p.WorkingSet64 -gt $peakWS) { $peakWS = $p.WorkingSet64 }
                if ($p.PrivateMemorySize64 -gt $peakPrivate) { $peakPrivate = $p.PrivateMemorySize64 }
                $cpuTime = $p.TotalProcessorTime
            } catch { }
            Start-Sleep -Milliseconds 20
        }
        $ended = [DateTime]::UtcNow.Ticks
        Remove-Item Env:\ROUTER_TRACE
        $marks = @{}; $frames = ''
        foreach ($line in Get-Content $trace -ErrorAction SilentlyContinue) {
            $parts = $line -split ' '
            if ($parts[0] -eq 'frames') { $frames = $line -replace ' \d+$', ''; continue }
            $marks[$parts[0]] = [long]$parts[-1]
        }
        Remove-Item $trace -ErrorAction SilentlyContinue
        $visible = if ($marks.visible) { ($marks.visible - $launched) / 1e4 } else { $null }
        $worst = if ($frames -match 'worst ([\d.]+)') { [double]$Matches[1] } else { $null }
        $count = if ($frames -match 'frames (\d+)') { [int]$Matches[1] } else { $null }
        [pscustomobject]@{
            Round = $round; Style = $style; ExitCode = $p.ExitCode
            VisibleMs = [math]::Round($visible); OnScreenS = [math]::Round(($ended - $launched) / 1e7, 2)
            PeakMB = [math]::Round($peakWS / 1MB); OwnMB = [math]::Round($peakPrivate / 1MB)
            CpuMs = [math]::Round($cpuTime.TotalMilliseconds); Frames = $count; WorstGapMs = $worst
        }
        Start-Sleep -Milliseconds 400
    }
}
$rows | Format-Table -AutoSize | Out-String -Width 160
'Averages (round 1 is the cold start, so it is left out when there is more than one round):'
foreach ($style in 'rich', 'light') {
    $set = @($rows | Where-Object { $_.Style -eq $style -and ($Rounds -eq 1 -or $_.Round -gt 1) })
    $avg = { param($name) [math]::Round(($set | Measure-Object $name -Average).Average, 1) }
    "{0,-6} visible after {1} ms, peak {2} MB (own {3} MB), CPU {4} ms, worst frame gap {5} ms; first (cold): visible {6} ms" -f $style, (& $avg VisibleMs), (& $avg PeakMB), (& $avg OwnMB), (& $avg CpuMs), (& $avg WorstGapMs), ($rows | Where-Object { $_.Style -eq $style -and $_.Round -eq 1 }).VisibleMs
}

'--- Light clicks (sent to the card directly; the mouse is not moved)'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class NotifyClick {
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
'@
$null = [NotifyClick]::SetProcessDPIAware()
$g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $scale = $g.DpiX / 96; $g.Dispose()
foreach ($case in @(@('gear', 269, 34, $true), @('text', 150, 34, $false))) {
    $trace = Join-Path $env:TEMP "notify-click-$([guid]::NewGuid().ToString('N')).txt"
    $env:ROUTER_TRACE = $trace
    $p = Start-Process $Exe '--preview-light' -PassThru
    Start-Sleep -Milliseconds 900
    $x = [int]($case[1] * $scale); $y = [int]($case[2] * $scale)
    $null = [NotifyClick]::PostMessageW($p.MainWindowHandle, 0x202, [IntPtr]::Zero, [IntPtr](($y -shl 16) -bor $x))
    $clock = [Diagnostics.Stopwatch]::StartNew(); $p.WaitForExit(); Remove-Item Env:\ROUTER_TRACE
    $gear = [bool](Select-String -Path $trace -Pattern '^gear ' -Quiet)
    Remove-Item $trace -ErrorAction SilentlyContinue
    $ok = ($gear -eq $case[3]) -and $clock.Elapsed.TotalSeconds -lt 1
    "click on {0}: closed {1:0.00} s after the click, gear reported: {2}  {3}" -f $case[0], $clock.Elapsed.TotalSeconds, $gear, $(if ($ok) { 'ok' } else { 'WRONG' })
}
'Notes: Rich stays about 3.2 s and Light 5 s, so CPU time is not a like-for-like comparison. Frame gaps are measured during movement; at 60 Hz a smooth frame is about 16.7 ms.'
