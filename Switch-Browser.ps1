# Toggles the Windows default browser between Brave and Google Chrome
# by pressing "Set default" on the browser's page in Windows Settings.
# The Settings window is kept invisible and a banner at the top center reports progress.
$ErrorActionPreference = 'Stop'

# Ignore a second click while a switch is already running.
$mutex = New-Object System.Threading.Mutex($false, 'Local\AutomaticBrowserSwitcher')
try { if (-not $mutex.WaitOne(0)) { exit 0 } } catch [System.Threading.AbandonedMutexException] { }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, UIAutomationClient, UIAutomationTypes
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Threading;
public static class SwitchWin {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string cls, string title);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int index);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int index, int value);
    [DllImport("user32.dll")] static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);

    const int ExStyle = -20, Layered = 0x80000, ClickThrough = 0x20;
    public static IntPtr Window;
    static int originalStyle;
    static volatile bool holding;
    static Thread thread;

    // Watches for the Settings window and keeps it fully transparent until Release is called.
    // Its position and size are never changed, so Windows remembers them as before.
    public static void Hold() {
        Window = IntPtr.Zero;
        holding = true;
        thread = new Thread(() => {
            while (holding) {
                IntPtr h = FindWindow("ApplicationFrameWindow", "Settings");
                if (h != IntPtr.Zero) {
                    int style = GetWindowLong(h, ExStyle);
                    if (h != Window) originalStyle = style & ~(Layered | ClickThrough);
                    if ((style & (Layered | ClickThrough)) != (Layered | ClickThrough)) {
                        SetWindowLong(h, ExStyle, style | Layered | ClickThrough);
                        SetLayeredWindowAttributes(h, 0, 0, 2);
                    }
                    // Windows pauses a minimized Settings window, so restore it (unseen).
                    if (IsIconic(h)) ShowWindow(h, 4);
                    Window = h;
                }
                Thread.Sleep(1);
            }
        });
        thread.IsBackground = true;
        thread.Start();
    }

    static void Release() {
        holding = false;
        if (thread != null) thread.Join();
    }

    // Closes Settings while it is still invisible. If it does not close, makes it visible again.
    public static void Close() {
        Release();
        if (Window == IntPtr.Zero) return;
        PostMessage(Window, 0x0010, IntPtr.Zero, IntPtr.Zero);
        for (int i = 0; i < 150 && IsWindow(Window); i++) Thread.Sleep(10);
        if (IsWindow(Window)) {
            SetLayeredWindowAttributes(Window, 0, 255, 2);
            SetWindowLong(Window, ExStyle, originalStyle);
        }
        Window = IntPtr.Zero;
    }
}
'@

# ---- Banner: dark with an orange accent. Icons come from the built-in Segoe icon font. ----
$IconSync = [string][char]0xE895
$IconDone = [string][char]0xE73E
$IconFail = [string][char]0xE783

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Switch Browser" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize"
        SizeToContent="Height" Width="420">
  <Border x:Name="Card" Margin="12" CornerRadius="12" Background="#1B1B1F" BorderBrush="#FF7A1A" BorderThickness="1.5">
    <Border.Effect><DropShadowEffect BlurRadius="14" ShadowDepth="3" Opacity="0.45"/></Border.Effect>
    <Grid Margin="16,14">
      <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <Border x:Name="Badge" Width="36" Height="36" CornerRadius="18" Background="#FF7A1A" VerticalAlignment="Center">
        <TextBlock x:Name="Icon" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="18" Foreground="#1B1B1F"
                   HorizontalAlignment="Center" VerticalAlignment="Center"/>
      </Border>
      <StackPanel Grid.Column="1" Margin="14,0,0,0" VerticalAlignment="Center">
        <TextBlock x:Name="Title" FontFamily="Segoe UI Semibold" FontSize="15" Foreground="#FFFFFF" TextWrapping="Wrap"/>
        <TextBlock x:Name="Detail" FontFamily="Segoe UI" FontSize="12" Foreground="#B8B8C0" TextWrapping="Wrap" Margin="0,2,0,0"/>
      </StackPanel>
    </Grid>
  </Border>
</Window>
'@
$banner = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))

# Lets the banner repaint while the script waits.
function Wait-Ui([int]$Milliseconds) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    do {
        $banner.Dispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::Background)
        Start-Sleep -Milliseconds 15
    } while ($clock.ElapsedMilliseconds -lt $Milliseconds)
}

function Set-Banner($Icon, $Title, $Detail, $Color = '#FF7A1A') {
    $brush = (New-Object Windows.Media.BrushConverter).ConvertFromString($Color)
    $banner.FindName('Icon').Text = $Icon
    $banner.FindName('Title').Text = $Title
    $banner.FindName('Detail').Text = $Detail
    $banner.FindName('Badge').Background = $brush
    $banner.FindName('Card').BorderBrush = $brush
}

function Get-DefaultProgId {
    $base = 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https'
    # Newer Windows 11 builds record the default in UserChoiceLatest; older ones in UserChoice.
    $latest = Get-ItemProperty "$base\UserChoiceLatest\ProgId" -ErrorAction SilentlyContinue
    if ($latest) { return $latest.ProgId }
    (Get-ItemProperty "$base\UserChoice").ProgId
}

$failed = $false
try {
    if ((Get-DefaultProgId) -like 'Brave*') { $name = 'Google Chrome'; $progId = 'Chrome*' }
    else                                    { $name = 'Brave';         $progId = 'Brave*' }

    Set-Banner $IconSync "Switching to $name" 'This takes a few seconds'
    $area = [Windows.SystemParameters]::WorkArea
    $banner.Left = $area.Left + ($area.Width - $banner.Width) / 2
    $banner.Top = $area.Top + 4
    $banner.Show()
    Wait-Ui 100

    [SwitchWin]::Hold()
    Start-Process ('ms-settings:defaultapps?registeredAppMachine=' + [uri]::EscapeDataString($name))

    $clock = [Diagnostics.Stopwatch]::StartNew()
    while ([SwitchWin]::Window -eq [IntPtr]::Zero -and $clock.ElapsedMilliseconds -lt 8000) { Wait-Ui 30 }
    if ([SwitchWin]::Window -eq [IntPtr]::Zero) { throw 'The Settings window did not open.' }
    $byId = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::AutomationIdProperty, 'SystemSettings_DefaultApps_DefaultBrowserWithPinToStartAndTaskbarAction_Button')
    $window = [System.Windows.Automation.AutomationElement]::FromHandle([SwitchWin]::Window)

    # Wait until the button for the wanted browser (not a previously open page) appears.
    $button = $null
    $clock.Restart()
    while (-not $button -and $clock.ElapsedMilliseconds -lt 12000) {
        Wait-Ui 200
        $found = $window.FindFirst('Descendants', $byId)
        if ($found -and $found.Current.Name -like "*$name*" -and $found.Current.IsEnabled) { $button = $found }
    }
    if (-not $button) { throw "Could not find the 'Set default' button for $name." }

    $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()

    for ($i = 0; $i -lt 20 -and (Get-DefaultProgId) -notlike $progId; $i++) { Wait-Ui 250 }
    if ((Get-DefaultProgId) -notlike $progId) { throw "Pressed the button, but the default did not change to $name." }

    [SwitchWin]::Close()
    Set-Banner $IconDone "Default is now $name" 'Links will open in this browser'
    Wait-Ui 2000
    for ($opacity = 1.0; $opacity -gt 0; $opacity -= 0.1) { $banner.Opacity = $opacity; Wait-Ui 25 }
}
catch {
    $failed = $true
    $reason = $_.Exception.Message
    try { [SwitchWin]::Close() } catch { }
    # The failure banner stays until it is clicked.
    Set-Banner $IconFail 'Browser not switched' "$reason Click to dismiss." '#FF4D3D'
    if (-not $banner.IsVisible) { $banner.Show() }
    $script:dismissed = $false
    $banner.Add_MouseLeftButtonUp({ $script:dismissed = $true })
    while (-not $script:dismissed -and $banner.IsVisible) { Wait-Ui 100 }
}
finally {
    $banner.Close()
    $mutex.ReleaseMutex()
}
if ($failed) { exit 1 }
