# Checks whether Brave or Chrome asks to be the default browser, by opening it with a
# throwaway profile and capturing its window. Only those test windows are closed; the
# user's own browser windows are never touched. EXPERIMENT - never release from this branch.
param([Parameter(Mandatory)][ValidateSet('Brave', 'Chrome')][string]$Browser, [Parameter(Mandatory)][string]$Shot, [int]$Seconds = 8, [int]$Launches = 2, [switch]$OpenActionButton, [string]$Url = 'about:blank')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing @'
using System; using System.Drawing; using System.Runtime.InteropServices; using System.Text;
public static class Shot {
    delegate bool EnumProc(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint id);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    struct RECT { public int L, T, R, B; }
    public static IntPtr Find(int[] ids) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((h, p) => { uint id; GetWindowThreadProcessId(h, out id); var c = new StringBuilder(64); GetClassName(h, c, 64);
            if (Array.IndexOf(ids, (int)id) >= 0 && IsWindowVisible(h) && c.ToString() == "Chrome_WidgetWin_1") { RECT r; GetWindowRect(h, out r); if (r.R - r.L > 300) found = h; }
            return true; }, IntPtr.Zero);
        return found;
    }
    public static void Save(IntPtr h, string file) {
        RECT r; GetWindowRect(h, out r);
        using (var b = new Bitmap(r.R - r.L, r.B - r.T)) {
            using (var g = Graphics.FromImage(b)) { var dc = g.GetHdc(); PrintWindow(h, dc, 2); g.ReleaseHdc(dc); }
            b.Save(file);
        }
    }
}
'@
$null = [Shot]::SetProcessDPIAware()
$name = @{ Brave = 'Brave'; Chrome = 'Google Chrome' }[$Browser]
$exe = ((Get-ItemProperty "HKLM:\SOFTWARE\Clients\StartMenuInternet\$name\shell\open\command").'(default)').Trim('"')
$profile = Join-Path $env:TEMP "router-prompt-test-$Browser-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
$null = New-Item -ItemType Directory $profile
try {
    # Browsers hold some prompts back on a brand-new profile, so it is started more than once.
    foreach ($launch in 1..$Launches) {
        $null = Start-Process $exe -ArgumentList "--user-data-dir=`"$profile`"", '--no-first-run', '--new-window', $Url -PassThru
        Start-Sleep $Seconds
        $ids = @(Get-CimInstance Win32_Process -Filter "Name='$(Split-Path $exe -Leaf)'" | Where-Object CommandLine -like "*$profile*" | ForEach-Object { [int]$_.ProcessId })
        if ($launch -lt $Launches) {
            # Close the test browser the way a person would (its window), then wait for it to exit.
            Get-Process -Id $ids -ErrorAction SilentlyContinue | ForEach-Object { $null = $_.CloseMainWindow() }
            $wait = [Diagnostics.Stopwatch]::StartNew()
            while ((Get-Process -Id $ids -ErrorAction SilentlyContinue) -and $wait.Elapsed.TotalSeconds -lt 15) { Start-Sleep -Milliseconds 300 }
            continue
        }
        $window = [Shot]::Find($ids)
        if ($window -eq [IntPtr]::Zero) { throw 'The test window was not found.' }
        [Shot]::Save($window, $Shot)
        "saved $Shot"
        if ($OpenActionButton) {
            Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
            $root = [System.Windows.Automation.AutomationElement]::FromHandle($window)
            $button = $root.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -like 'Action required*' } | Select-Object -First 1
            if ($button) {
                $pattern = $null
                if ($button.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$pattern)) { $pattern.Invoke() } else { 'button cannot be pressed' }
                Start-Sleep 2
                $menuShot = $Shot -replace '\.png$', '-action.png'
                [Shot]::Save($window, $menuShot)
                "saved $menuShot"
                $texts = $root.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name } | Where-Object { $_ -match '(?i)default|password|sign|update|relaunch|managed' } | Select-Object -Unique
                "menu text: $($texts -join ' | ')"
            }
            else { 'no Action required button' }
        }
    }
}
finally {
    # Close only the test browser (its command line names the throwaway profile).
    Get-CimInstance Win32_Process -Filter "Name='$(Split-Path $exe -Leaf)'" | Where-Object CommandLine -like "*$profile*" |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep 2
    Remove-Item $profile -Recurse -Force -ErrorAction SilentlyContinue
}
