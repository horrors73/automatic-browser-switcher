# Toggles the Windows default browser between Brave and Google Chrome
# by pressing "Set default" on the browser's page in Windows Settings.
# The Settings window is kept invisible and a banner at the top center reports progress.
# The taskbar icon then shows which browser is the default.
# Since 2.0 this is the way used until fast switching is set up (SwitchBrowser.exe runs it).
# -UpdateIcon only redraws that icon, without switching (the installer uses this).
# -SetupArt only draws the pictures for the setup program into the given folder.
# -CheckUpdate only checks for an update (SwitchBrowser.exe runs it after a fast switch).
# -Target makes that browser the default (the uninstaller hands the default back with it).
#   -Target 'Switch Browser' sets up fast switching: Switch Browser itself becomes the default.
param([switch]$UpdateIcon, [string]$SetupArt, [switch]$CheckUpdate, [ValidateSet('', 'Brave', 'Google Chrome', 'Switch Browser')][string]$Target = '')
$SettingUp = $Target -eq 'Switch Browser'
$ErrorActionPreference = 'Stop'

# Ignore a second click while a switch is already running.
$mutex = New-Object System.Threading.Mutex($false, 'Local\AutomaticBrowserSwitcher')
# Drawing the setup pictures and checking for updates switch nothing, so they do not wait their turn.
if (-not $SetupArt -and -not $CheckUpdate) {
    try { if (-not $mutex.WaitOne(0)) { exit 0 } } catch [System.Threading.AbandonedMutexException] { }
}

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

    // Safety net: a switch that is stuck is ended, so that the button keeps working.
    // Where it got to is written to a file, to help find the cause.
    public static string Step = "start";
    static Timer watchdog;
    public static void Watch(int milliseconds, string report) {
        watchdog = new Timer(state => {
            try { System.IO.File.WriteAllText(report, DateTime.Now.ToString("s") + " stopped after: " + Step); } catch { }
            holding = false;
            if (Window != IntPtr.Zero) PostMessage(Window, 0x0010, IntPtr.Zero, IntPtr.Zero);
            Environment.Exit(2);
        }, null, milliseconds, Timeout.Infinite);
    }
    public static void Unwatch() { if (watchdog != null) watchdog.Dispose(); }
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

# ---- Notification card ----
. "$PSScriptRoot\Banner.ps1"

if ($CheckUpdate) {
    try { . "$PSScriptRoot\Update.ps1"; Invoke-UpdateCheck $mutex } catch { }
    exit 0
}

$data = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
# The browser that is switched on: the Windows default, or with fast switching (where the
# default is Switch Browser itself) the one in choice.txt.
function Get-SwitchedOn {
    $id = Get-DefaultProgId
    if ($id -like 'Brave*') { return 'Brave' }
    if ($id -like 'Chrome*') { return 'Google Chrome' }
    $choice = Get-Content "$data\choice.txt" -ErrorAction SilentlyContinue
    if ($choice -eq 'Google Chrome') { 'Google Chrome' } else { 'Brave' }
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

# Draws the icon only when the saved one is out of date: a note beside it records which
# browser files and which version of the drawing it was drawn from.
function Save-SwitchIcon([string]$Default, [string]$Path) {
    $files = foreach ($browser in 'Brave', 'Google Chrome') {
        $value = (Get-ItemProperty "HKLM:\SOFTWARE\Clients\StartMenuInternet\$browser\DefaultIcon").'(default)'
        ($value -replace ',\s*-?\d+$').Trim('"')
    }
    # Raise IconDrawing when the drawing itself changes, so the icons are drawn again.
    $IconDrawing = 'icons-2'
    $drawnFrom = (@($files | ForEach-Object {
        $file = Get-Item -LiteralPath $_
        "$($file.FullName)|$($file.Length)|$($file.LastWriteTimeUtc.Ticks)"
    }) + $IconDrawing) -join ';'
    $note = "$Path.from"
    if ((Test-Path -LiteralPath $Path) -and (Test-Path -LiteralPath $note) -and
        [string](Get-Content -LiteralPath $note -TotalCount 1) -eq $drawnFrom) { return }
    New-SwitchIcon $Default $Path
    Set-Content -LiteralPath $note $drawnFrom
}

# Points the Switch Browser shortcuts (taskbar pin, desktop, Start menu) at the icon
# for the current default browser. A pin made from the desktop shortcut copies its icon.
function Update-ShortcutIcons([string]$Default) {
    $places = "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar",
        [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')
    $shell = New-Object -ComObject WScript.Shell
    $links = @(Get-ChildItem $places -Filter *.lnk -ErrorAction SilentlyContinue |
        ForEach-Object { $shell.CreateShortcut($_.FullName) } |
        Where-Object { $_.Arguments -like '*Switch-Browser.ps1*' -or $_.TargetPath -like '*\SwitchBrowser.exe' })
    if (-not $links) { return }

    $folder = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
    $null = New-Item -ItemType Directory -Force $folder
    $icon = if ($Default -like '*Brave*') { "$folder\default-is-brave.ico" } else { "$folder\default-is-chrome.ico" }
    Save-SwitchIcon $(if ($Default -like '*Brave*') { 'Brave' } else { 'Google Chrome' }) $icon

    foreach ($link in $links) { $link.IconLocation = "$icon,0"; $link.Save() }
    # Only this notification made the taskbar redraw the icon every time.
    [SwitchWin]::SHChangeNotify(0x08000000, 0x1000, [IntPtr]::Zero, [IntPtr]::Zero)
}

# The two taskbar icons on the setup program's colours, drawn from this PC's browsers.
function New-SetupArt([string]$Folder) {
    $icons = foreach ($browser in 'Brave', 'Google Chrome') {
        $file = "$Folder\art-$($browser[0]).ico"
        New-SwitchIcon $browser $file
        $decoder = [Windows.Media.Imaging.BitmapDecoder]::Create([uri]$file, 'None', 'OnLoad')
        $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
        $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create(($decoder.Frames | Where-Object PixelWidth -eq 256 | Select-Object -First 1)))
        $stream = New-Object System.IO.MemoryStream
        $encoder.Save($stream)
        New-Object System.Drawing.Bitmap($stream)
    }
    $top = [System.Drawing.ColorTranslator]::FromHtml('#24365F')
    $bottom = [System.Drawing.ColorTranslator]::FromHtml('#0F1422')

    # The tall picture: Brave default above, Chrome default below, a blue drop between.
    $side = New-Object System.Drawing.Bitmap(492, 942)
    $g = [System.Drawing.Graphics]::FromImage($side)
    Set-Quality $g
    $area = New-Object System.Drawing.Rectangle(0, 0, 492, 942)
    $g.FillRectangle((New-Object System.Drawing.Drawing2D.LinearGradientBrush($area, $top, $bottom, [single]90)), $area)
    $g.DrawImage($icons[0], 121, 160, 250, 250)
    $blue = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#4285F4'))
    $g.FillEllipse($blue, 233, 442, 26, 26)
    $g.FillEllipse($blue, 228, 483, 36, 36)
    $g.FillEllipse($blue, 233, 534, 26, 26)
    $g.DrawImage($icons[1], 121, 592, 250, 250)
    $side.Save("$Folder\side.bmp", [System.Drawing.Imaging.ImageFormat]::Bmp)
    $g.Dispose(); $side.Dispose()

    # The small picture in the header: the icon for the current default.
    $small = New-Object System.Drawing.Bitmap(174, 174)
    $g = [System.Drawing.Graphics]::FromImage($small)
    Set-Quality $g
    $g.Clear([System.Drawing.ColorTranslator]::FromHtml('#121826'))
    $current = if ((Get-DefaultProgId) -like 'Brave*') { 0 } else { 1 }
    $g.DrawImage($icons[$current], 12, 12, 150, 150)
    $small.Save("$Folder\small.bmp", [System.Drawing.Imaging.ImageFormat]::Bmp)
    $g.Dispose(); $small.Dispose()
    $icons | ForEach-Object { $_.Dispose() }
}

if ($SetupArt) {
    New-SetupArt $SetupArt
    exit 0
}

if ($UpdateIcon) {
    try {
        # Both icons: SwitchBrowser.exe only points shortcuts at them, it does not draw them.
        $null = New-Item -ItemType Directory -Force $data
        Save-SwitchIcon 'Brave' "$data\default-is-brave.ico"
        Save-SwitchIcon 'Google Chrome' "$data\default-is-chrome.ico"
        Update-ShortcutIcons (Get-SwitchedOn)
    }
    finally { $mutex.ReleaseMutex() }
    exit 0
}

$failed = $false
$null = New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
[SwitchWin]::Watch(45000, "$env:LOCALAPPDATA\AutomaticBrowserSwitcher\last-hang.txt")
$banner = New-Card 'Switch Browser'
try {
    if ($Target) { $name = $Target }
    elseif ((Get-DefaultProgId) -like 'Brave*') { $name = 'Google Chrome' }
    else { $name = 'Brave' }
    if ($SettingUp) { $short = 'Switch Browser'; $progId = 'AutomaticBrowserSwitcher.Link' }
    elseif ($name -eq 'Brave') { $short = 'Brave'; $progId = 'Brave*' } else { $short = 'Chrome'; $progId = 'Chrome*' }
    # Switch Browser is registered for this user only; the browsers for all users.
    $page = if ($SettingUp) { 'ms-settings:defaultapps?registeredAppUser=AutomaticBrowserSwitcher' }
            else { 'ms-settings:defaultapps?registeredAppMachine=' + [uri]::EscapeDataString($name) }

    # A toggle with the current browser on its knob, which slides over once the switch is done.
    if (-not $SettingUp) { try {
        $folder = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
        $icons = @{}
        foreach ($browser in 'Brave', 'Google Chrome') {
            $key = if ($browser -eq 'Brave') { 'brave' } else { 'chrome' }
            $icons[$browser] = "$folder\default-is-$key.ico"
            if (-not (Test-Path $icons[$browser])) { New-SwitchIcon $browser $icons[$browser] }
        }
        $other = if ($name -eq 'Brave') { 'Google Chrome' } else { 'Brave' }
        Set-CardToggle $banner $icons[$other] $icons[$name] ($name -ne 'Brave')
    }
    catch { } }
    if ($SettingUp) { Set-Card $banner 'Setting up fast switching' 'A few seconds' busy }
    else { Set-Card $banner "Switching to $short" 'A few seconds' busy }
    [SwitchWin]::Step = 'showing the card'
    Show-Card $banner
    # Settings starts while the capsule is still falling.
    $falling = [Diagnostics.Stopwatch]::StartNew()
    Wait-Card $banner 60
    [SwitchWin]::Step = 'opening Settings'

    [SwitchWin]::Hold()
    Start-Process $page

    $clock = [Diagnostics.Stopwatch]::StartNew()
    while ([SwitchWin]::Window -eq [IntPtr]::Zero -and $clock.ElapsedMilliseconds -lt 8000) { Wait-Card $banner 30 }
    if ([SwitchWin]::Window -eq [IntPtr]::Zero) { throw 'The Settings window did not open.' }
    # Searching Settings holds up the card, so the drop finishes unfurling first.
    while ($falling.ElapsedMilliseconds -lt 900) { Wait-Card $banner 30 }
    $byId = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::AutomationIdProperty, 'SystemSettings_DefaultApps_DefaultBrowserWithPinToStartAndTaskbarAction_Button')
    $anyButton = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)
    $window = [System.Windows.Automation.AutomationElement]::FromHandle([SwitchWin]::Window)

    # Wait until the button for the wanted browser (not a previously open page) appears.
    [SwitchWin]::Step = 'looking for the button'
    $button = $null
    $clock.Restart()
    while (-not $button -and $clock.ElapsedMilliseconds -lt 12000) {
        Wait-Card $banner 200
        $found = $window.FindFirst('Descendants', $byId)
        # An app registered for one user may have a differently named button.
        if (-not $found -and $SettingUp) {
            $found = $window.FindAll('Descendants', $anyButton) | Where-Object { $_.Current.AutomationId -like '*DefaultBrowser*Button' } | Select-Object -First 1
        }
        if ($found -and $found.Current.Name -like "*$name*" -and $found.Current.IsEnabled) { $button = $found }
    }
    if (-not $button) { throw "Could not find the 'Set default' button for $name." }
    [SwitchWin]::Step = 'pressing the button'
    # Pressed on another thread: the call waits for Settings, and made from the card's own
    # thread the two could end up waiting for each other.
    $pattern = $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
    $press = [Delegate]::CreateDelegate([Action], $pattern, $pattern.GetType().GetMethod('Invoke'))
    $null = [System.Threading.Tasks.Task]::Run([Action]$press)
    [SwitchWin]::Step = 'finishing'

    for ($i = 0; $i -lt 20 -and (Get-DefaultProgId) -notlike $progId; $i++) { Wait-Card $banner 250 }
    if ((Get-DefaultProgId) -notlike $progId) { throw "Pressed the button, but the default did not change to $name." }

    [SwitchWin]::Close()
    if ($SettingUp) {
        try { Update-ShortcutIcons (Get-SwitchedOn) } catch { }
        Set-Card $banner 'Fast switching is on' 'Switching now takes 0.1 s' done
    }
    else {
        # Fast switching, once set up, starts from the same browser.
        try { Set-Content "$data\choice.txt" $name -NoNewline } catch { }
        # A problem with the icon must not turn a successful switch into a failure.
        try { Update-ShortcutIcons $name } catch { }
        Move-CardToggle $banner
        Set-Card $banner "$short is default" "Links open in $short" done
    }
    Wait-Card $banner 2000
    Close-Card $banner
}
catch {
    $failed = $true
    $reason = $_.Exception.Message
    try { [SwitchWin]::Close() } catch { }
    # The failure card stays until it is clicked.
    if ($SettingUp) {
        # Could not press it unseen: Settings opens on the page for the user to press it.
        try { Start-Process $page } catch { }
        Set-Card $banner 'Not set up yet' 'Press "Set default" for Switch Browser in Settings. Click to close.' fail
    }
    else { Set-Card $banner 'Not switched' "$reason Click to close." fail }
    if (-not $banner.IsVisible) { Show-Card $banner }
    # The failure card may wait as long as the user likes.
    [SwitchWin]::Unwatch()
    $script:dismissed = $false
    $banner.Add_MouseLeftButtonUp({ $script:dismissed = $true })
    while (-not $script:dismissed -and $banner.IsVisible) { Wait-Card $banner 100 }
}
finally {
    [SwitchWin]::Unwatch()
    $banner.Close()
    $mutex.ReleaseMutex()
}
if ($failed) { exit 1 }
# Uninstalling: no update offer.
if ($Target) { exit 0 }

# Offer a newer version. A problem here must never look like a failed switch.
try {
    . "$PSScriptRoot\Update.ps1"
    Invoke-UpdateCheck $mutex
}
catch { }
