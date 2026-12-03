# Toggles the Windows default browser between Brave and Google Chrome
# by pressing "Set default" on the browser's page in Windows Settings.
# The Settings window is kept invisible and a banner at the top center reports progress.
# The taskbar icon then shows which browser is the default.
# -UpdateIcon only redraws that icon, without switching (the installer uses this).
param([switch]$UpdateIcon)
$ErrorActionPreference = 'Stop'

# Ignore a second click while a switch is already running.
$mutex = New-Object System.Threading.Mutex($false, 'Local\AutomaticBrowserSwitcher')
try { if (-not $mutex.WaitOne(0)) { exit 0 } } catch [System.Threading.AbandonedMutexException] { }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, UIAutomationClient, UIAutomationTypes, System.Drawing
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

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern uint PrivateExtractIcons(string file, int index, int cx, int cy, IntPtr[] icons, uint[] ids, uint count, uint flags);
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr icon);
    [DllImport("shell32.dll")] public static extern void SHChangeNotify(int id, uint flags, IntPtr item1, IntPtr item2);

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

# ---- Taskbar icon: shows which browser is the default. ----
# Brave default: the Brave lion in Chrome's colours, with black eye, nose and mouth lines.
# Chrome default: the Chrome ring with the Brave lion in the middle.
# Both are built from the browsers installed on this PC.
function Add-IconArt {
    if ('IconArt' -as [type]) { return }
    Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
public static class IconArt {
    // 0 for the lion's orange and red, 1 for its white face, in between on the soft edges.
    static double Whiteness(Color p, int x) {
        double low = x < 102 ? 90 : x > 154 ? 36 : 90 - (x - 102) * 54.0 / 52;
        return Math.Min(1.0, Math.Max(0.0, (p.G - low - 8) / (247 - low)));
    }
    static int Mix(int colour, double white) { return (int)(colour + (255 - colour) * white); }

    // The inner part of the lion's face, as points on a 100 x 100 grid.
    static readonly double[,] Face = { {50,17}, {70,18}, {80,33}, {68,48}, {70,57}, {64,62.5},
                                       {50,61.5}, {36,62.5}, {30,57}, {32,48}, {20,33}, {30,18} };
    static bool InFace(double x, double y) {
        bool inside = false;
        for (int i = 0, j = Face.GetLength(0) - 1; i < Face.GetLength(0); j = i++)
            if ((Face[i, 1] > y) != (Face[j, 1] > y) &&
                x < (Face[j, 0] - Face[i, 0]) * (y - Face[i, 1]) / (Face[j, 1] - Face[i, 1]) + Face[i, 0])
                inside = !inside;
        return inside;
    }

    // Outside the face, orange and red take Chrome's ring colours. Inside it they turn black.
    // White stays white.
    public static Bitmap ChromeColouredLion(Bitmap lion, Bitmap chrome) {
        Bitmap result = new Bitmap(256, 256);
        for (int y = 0; y < 256; y++)
            for (int x = 0; x < 256; x++) {
                Color p = lion.GetPixel(x, y);
                if (p.A == 0) continue;
                double white = Whiteness(p, x);
                if (InFace((x + 0.5) / 2.56, (y + 0.5) / 2.56)) {
                    int shade = Mix(16, white);
                    result.SetPixel(x, y, Color.FromArgb(p.A, shade, shade, shade));
                    continue;
                }
                double dx = x - 128, dy = y - 128, d = Math.Max(1.0, Math.Sqrt(dx * dx + dy * dy));
                Color q = chrome.GetPixel((int)(128 + dx / d * 100), (int)(128 + dy / d * 100));
                result.SetPixel(x, y, Color.FromArgb(p.A, Mix(q.R, white), Mix(q.G, white), Mix(q.B, white)));
            }
        return result;
    }
}
'@
}

function Get-BrowserImage($Name) {
    $value = (Get-ItemProperty "HKLM:\SOFTWARE\Clients\StartMenuInternet\$Name\DefaultIcon").'(default)'
    $file = ($value -replace ',\s*-?\d+$').Trim('"')
    $handles = New-Object IntPtr[] 1
    $null = [SwitchWin]::PrivateExtractIcons($file, 0, 256, 256, $handles, (New-Object uint32[] 1), 1, 0)
    if ($handles[0] -eq [IntPtr]::Zero) { throw "No icon found for $Name." }
    $image = [System.Drawing.Icon]::FromHandle($handles[0]).ToBitmap()
    $null = [SwitchWin]::DestroyIcon($handles[0])
    New-Object System.Drawing.Bitmap($image, 256, 256)
}

function Set-Quality($g) {
    $g.SmoothingMode = 'AntiAlias'
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'
}

# Chrome's three segments around a centre that holds the Brave lion. Drawn on a 100 x 100 grid.
function Draw-ChromeRing($g, $Chrome, $Lion) {
    $clear = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Transparent)
    $g.DrawImage($Chrome, 0, 0, 100, 100)

    # Cut out the centre and three straight slots that leave it at a tangent.
    $g.CompositingMode = 'SourceCopy'
    $g.FillEllipse($clear, 23, 23, 54, 54)
    foreach ($angle in 0, 120, 240) {
        $state = $g.Save()
        $g.TranslateTransform([single]50, [single]50)
        $g.RotateTransform([single]$angle)
        $g.FillRectangle($clear, [single]0, [single](-27), [single]58, [single]8.5)
        $g.Restore($state)
    }
    $g.CompositingMode = 'SourceOver'

    $g.DrawImage($Lion, 25, 25, 50, 50)
    $clear.Dispose()
}

function New-SwitchIcon([string]$Default, $Path) {
    Add-IconArt
    # Drawn large and scaled down, so that edges stay smooth at taskbar size.
    $large = New-Object System.Drawing.Bitmap(800, 800)
    $g = [System.Drawing.Graphics]::FromImage($large)
    Set-Quality $g
    $g.ScaleTransform(8, 8)
    $brave = Get-BrowserImage 'Brave'
    $chrome = Get-BrowserImage 'Google Chrome'
    if ($Default -eq 'Brave') {
        $lion = [IconArt]::ChromeColouredLion($brave, $chrome)
        $g.DrawImage($lion, 0, 0, 100, 100)
        $lion.Dispose()
    }
    else {
        Draw-ChromeRing $g $chrome $brave
    }
    $g.Dispose(); $brave.Dispose(); $chrome.Dispose()
    $images = foreach ($size in 16, 20, 24, 32, 40, 48, 64, 256) {
        $canvas = New-Object System.Drawing.Bitmap($size, $size)
        $g = [System.Drawing.Graphics]::FromImage($canvas)
        Set-Quality $g
        $g.DrawImage($large, 0, 0, $size, $size)
        $stream = New-Object System.IO.MemoryStream
        $canvas.Save($stream, [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $canvas.Dispose()
        [pscustomobject]@{ Size = $size; Data = $stream.ToArray() }
    }
    $large.Dispose()

    # An .ico file: header, one directory entry per size, then the PNG images.
    $out = New-Object System.IO.MemoryStream
    $w = New-Object System.IO.BinaryWriter($out)
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$images.Count)
    $offset = 6 + 16 * $images.Count
    foreach ($i in $images) {
        $w.Write([byte]($i.Size % 256)); $w.Write([byte]($i.Size % 256)); $w.Write([byte]0); $w.Write([byte]0)
        $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$i.Data.Length); $w.Write([uint32]$offset)
        $offset += $i.Data.Length
    }
    foreach ($i in $images) { $w.Write([byte[]]$i.Data) }
    $w.Flush()
    [System.IO.File]::WriteAllBytes($Path, $out.ToArray())
}

# Points the Switch Browser shortcuts (taskbar pin, desktop, Start menu) at the icon
# for the current default browser. A pin made from the desktop shortcut copies its icon.
function Update-ShortcutIcons([string]$Default) {
    $places = "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar",
        [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')
    $shell = New-Object -ComObject WScript.Shell
    $links = @(Get-ChildItem $places -Filter *.lnk -ErrorAction SilentlyContinue |
        ForEach-Object { $shell.CreateShortcut($_.FullName) } |
        Where-Object { $_.Arguments -like '*Switch-Browser.ps1*' })
    if (-not $links) { return }

    $folder = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
    $null = New-Item -ItemType Directory -Force $folder
    $icon = if ($Default -like '*Brave*') { "$folder\default-is-brave.ico" } else { "$folder\default-is-chrome.ico" }
    New-SwitchIcon $(if ($Default -like '*Brave*') { 'Brave' } else { 'Google Chrome' }) $icon

    foreach ($link in $links) { $link.IconLocation = "$icon,0"; $link.Save() }
    # Only this notification made the taskbar redraw the icon every time.
    [SwitchWin]::SHChangeNotify(0x08000000, 0x1000, [IntPtr]::Zero, [IntPtr]::Zero)
}

if ($UpdateIcon) {
    try { Update-ShortcutIcons (Get-DefaultProgId) }
    finally { $mutex.ReleaseMutex() }
    exit 0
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
    # A problem with the icon must not turn a successful switch into a failure.
    try { Update-ShortcutIcons $name } catch { }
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

# Offer a newer version. A problem here must never look like a failed switch.
try {
    . "$PSScriptRoot\Update.ps1"
    Invoke-UpdateCheck $mutex
}
catch { }
