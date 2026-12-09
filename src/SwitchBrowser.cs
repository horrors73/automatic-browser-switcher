// Switch Browser. Fast switching: this program is registered as a browser and chosen once as
// the Windows default. Every web link then comes here and is passed to Brave or Google Chrome,
// whichever is switched on. Switching only changes a saved choice, so it needs no Windows
// Settings. It never records or sends the links it opens. Until fast switching is set up, the
// taskbar button runs Switch-Browser.ps1, which changes the default through Windows Settings.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Threading;
using Microsoft.Win32;

static class Names
{
    // Must match AppVer in installer.iss (build.ps1 checks).
    public const string Version = "2.0.2";
    public const string AppKey = "AutomaticBrowserSwitcher";
    public const string ProgId = "AutomaticBrowserSwitcher.Link";
    public const string Title = "Switch Browser";
    // Shared with Switch-Browser.ps1, so that two switches never run at once.
    public const string SwitchLock = @"Local\AutomaticBrowserSwitcher";
    static readonly string Local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
    // Shared with Switch-Browser.ps1, which draws the icons here. Removed on uninstall.
    public static readonly string Data = Path.Combine(Local, "AutomaticBrowserSwitcher");
    public static readonly string ChoiceFile = Path.Combine(Data, "choice.txt");
    public static readonly string AppIcons = Data;
    public static string Exe { get { return Assembly.GetExecutingAssembly().Location; } }
    public static string Folder { get { return Path.GetDirectoryName(Exe); } }
}

// The 64-bit registry, also when this program runs as 32-bit (where Windows would otherwise
// show a separate 32-bit view of parts of it).
static class Hive
{
    public static readonly RegistryKey Machine = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64);
    public static readonly RegistryKey User = RegistryKey.OpenBaseKey(RegistryHive.CurrentUser, RegistryView.Registry64);
}

// Notification settings, one "name=value" per line in settings.txt, set by the Settings
// window (or router\Set-NotifySettings.ps1).
static class Settings
{
    public static readonly string Where = Path.Combine(Names.Data, "settings.txt");

    static System.Collections.Generic.List<string[]> All()
    {
        var all = new System.Collections.Generic.List<string[]>();
        try
        {
            foreach (string line in File.ReadAllLines(Where))
            {
                int eq = line.IndexOf('=');
                if (eq > 0) all.Add(new[] { line.Substring(0, eq).Trim().ToLowerInvariant(), line.Substring(eq + 1).Trim().ToLowerInvariant() });
            }
        }
        catch { }
        return all;
    }

    // The taskbar pin's effect when it changes: drop (the default), wobble, pop or none.
    public static string PinEffect
    {
        get
        {
            string value = Get("pin", "drop");
            return value == "none" || global::PinEffect.Effects.Contains(value) ? value : "drop";
        }
    }

    public static string Get(string name, string fallback)
    {
        foreach (var pair in All()) if (pair[0] == name) return pair[1];
        return fallback;
    }

    public static void Set(string name, string value)
    {
        var all = All().Where(p => p[0] != name).ToList();
        all.Add(new[] { name, value });
        Directory.CreateDirectory(Names.Data);
        File.WriteAllLines(Where, all.Select(p => p[0] + "=" + p[1]).ToArray());
    }

    // auto, rich or light.
    public static string Style { get { string s = Get("style", "light"); return s == "rich" || s == "auto" ? s : "light"; } }
    // Auto picks Light when Windows animations are off or battery saver is on, Rich otherwise.
    public static bool Light { get { string s = Style; return s == "light" || (s == "auto" && Calm()); } }
    public static bool AtRight { get { return Get("position", "center") == "right"; } }
    public static int ShowMs
    {
        get { int s; return int.TryParse(Get("seconds", "5"), out s) && (s == 3 || s == 5 || s == 8) ? s * 1000 : 5000; }
    }

    [StructLayout(LayoutKind.Sequential)]
    struct POWER { public byte AcLine, BatteryFlag, BatteryPercent, SaverOn; public int LifeTime, FullLifeTime; }
    [DllImport("kernel32.dll")] static extern bool GetSystemPowerStatus(out POWER status);
    [DllImport("user32.dll")] static extern bool SystemParametersInfoW(uint action, uint param, ref int value, uint ini);
    static bool Calm()
    {
        int animations = 1;
        SystemParametersInfoW(0x1042, 0, ref animations, 0);        // SPI_GETCLIENTAREAANIMATION
        POWER power;
        bool saver = GetSystemPowerStatus(out power) && power.SaverOn == 1;
        return animations == 0 || saver;
    }
}
// Where notifications go: just below a maximised window's title bar, so its minimise,
// maximise and close buttons are never covered.
static class Placement
{
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] static extern int GetDeviceCaps(IntPtr dc, int index);
    // In screen pixels: caption + frame + padding.
    public static int TitleBar() { return GetSystemMetrics(4) + GetSystemMetrics(33) + GetSystemMetrics(92); }
    // Screen pixels per 1/96 inch.
    public static double Scale()
    {
        IntPtr screen = GetDC(IntPtr.Zero);
        try { return GetDeviceCaps(screen, 90) / 96.0; } finally { ReleaseDC(IntPtr.Zero, screen); }
    }
}

static class Native
{
    [DllImport("shell32.dll")] public static extern void SHChangeNotify(int id, uint flags, IntPtr a, IntPtr b);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int MessageBoxW(IntPtr h, string text, string caption, uint type);
    public static void Tell(string text) { MessageBoxW(IntPtr.Zero, text, Names.Title, 0x40); }

    // Starts a program, or opens a page or link. Opening a page or link may start no new
    // process (Process.Start then returns null), so the result is only disposed when there is one.
    public static void Start(string target) { using (Process.Start(target)) { } }
    public static void Start(string exe, string arguments) { using (Process.Start(exe, arguments)) { } }
    public static void Start(ProcessStartInfo start) { using (Process.Start(start)) { } }

    // Opens a page of Windows Settings. Windows finishes opening it in the background, so this
    // waits for Settings to be running (up to 6 s): the program often ends right after.
    public static void OpenSettings(string page)
    {
        Start(page);
        var clock = Stopwatch.StartNew();
        System.Threading.Thread.Sleep(800);
        while (clock.ElapsedMilliseconds < 6000 && Process.GetProcessesByName("SystemSettings").Length == 0)
            System.Threading.Thread.Sleep(200);
    }
}

// Optional timings for tests: set ROUTER_TRACE to a file path.
static class Trace
{
    public static void Mark(string name)
    {
        string file = Environment.GetEnvironmentVariable("ROUTER_TRACE");
        if (string.IsNullOrEmpty(file)) return;
        try { File.AppendAllText(file, name + " " + DateTime.UtcNow.Ticks + Environment.NewLine); } catch { }
    }
}

static class Browsers
{
    public static readonly string[] All = { "Brave", "Google Chrome" };
    public static string Short(string b) { return b == "Brave" ? "Brave" : "Chrome"; }
    public static string Other(string b) { return b == "Brave" ? "Google Chrome" : "Brave"; }

    static string Read(RegistryKey root, string path, string name)
    {
        using (var key = root.OpenSubKey(path)) return key == null ? null : key.GetValue(name) as string;
    }

    // The command Windows itself runs to give this browser a link.
    public static string LinkCommand(string browser)
    {
        string assoc = @"SOFTWARE\Clients\StartMenuInternet\" + browser + @"\Capabilities\URLAssociations";
        string progId = Read(Hive.Machine, assoc, "https") ?? Read(Hive.User, assoc, "https");
        if (string.IsNullOrEmpty(progId) || progId == Names.ProgId) return null;
        string command = @"Software\Classes\" + progId + @"\shell\open\command";
        return Read(Hive.User, command, "") ?? Read(Hive.Machine, command, "");
    }

    // The command that opens the browser itself.
    public static string OpenCommand(string browser)
    {
        string path = @"SOFTWARE\Clients\StartMenuInternet\" + browser + @"\shell\open\command";
        return Read(Hive.Machine, path, "") ?? Read(Hive.User, path, "");
    }

    public static bool Installed(string b) { return LinkCommand(b) != null; }

    // The switched-on browser. Anything missing or unreadable falls back to an installed one.
    public static string Chosen()
    {
        string choice = null;
        try { choice = File.ReadAllText(Names.ChoiceFile).Trim(); } catch { }
        if (Array.IndexOf(All, choice) >= 0 && Installed(choice)) return choice;
        return All.FirstOrDefault(Installed);
    }

    public static void Choose(string browser)
    {
        Directory.CreateDirectory(Names.Data);
        string temp = Names.ChoiceFile + ".new";
        File.WriteAllText(temp, browser);
        if (File.Exists(Names.ChoiceFile)) File.Replace(temp, Names.ChoiceFile, null);
        else File.Move(temp, Names.ChoiceFile);
    }

    public static string DefaultProgId(string scheme)
    {
        string root = @"Software\Microsoft\Windows\Shell\Associations\UrlAssociations\" + scheme + @"\";
        return Read(Hive.User, root + @"UserChoiceLatest\ProgId", "ProgId")
            ?? Read(Hive.User, root + "UserChoice", "ProgId") ?? "";
    }

    // Both kinds of web link must come here.
    public static bool RouterIsDefault() { return DefaultProgId("https") == Names.ProgId && DefaultProgId("http") == Names.ProgId; }

    // Splits a registered command into the program and the rest.
    public static bool Split(string command, out string exe, out string rest)
    {
        exe = rest = null;
        if (string.IsNullOrEmpty(command)) return false;
        command = command.Trim();
        if (command.StartsWith("\""))
        {
            int end = command.IndexOf('"', 1);
            if (end < 0) return false;
            exe = command.Substring(1, end - 1);
            rest = command.Substring(end + 1).Trim();
        }
        else
        {
            int space = command.IndexOf(' ');
            exe = space < 0 ? command : command.Substring(0, space);
            rest = space < 0 ? "" : command.Substring(space + 1).Trim();
        }
        return exe.Length > 0;
    }
}

static class Links
{
    // Works out what to run for a link, or why it is refused.
    public static bool Plan(string raw, out string exe, out string arguments, out string reason)
    {
        exe = arguments = reason = null;
        string url = (raw ?? "").Trim();
        Uri uri;
        bool web = url.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || url.StartsWith("https://", StringComparison.OrdinalIgnoreCase);
        if (!web || url.IndexOfAny(new[] { '\r', '\n', '\0' }) >= 0 || !Uri.TryCreate(url, UriKind.Absolute, out uri) ||
            (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps))
        {
            reason = "Only http and https web links are opened.";
            return false;
        }
        string browser = Browsers.Chosen();
        if (browser == null) { reason = "Neither Brave nor Google Chrome is installed."; return false; }
        string rest;
        if (!Browsers.Split(Browsers.LinkCommand(browser), out exe, out rest)) { reason = "The browser's link command could not be read."; return false; }

        const string single = "--single-argument %1";
        if (rest.EndsWith(single))
            // The browser takes the rest of the line as one link, exactly as when Windows runs it.
            arguments = rest.Substring(0, rest.Length - 2) + url;
        else
        {
            // An older form: give a normalised link, which contains no quotes or spaces.
            string safe = "\"" + uri.AbsoluteUri + "\"";
            if (rest.Contains("\"%1\"")) arguments = rest.Replace("\"%1\"", safe);
            else if (rest.Contains("%1")) arguments = rest.Replace("%1", safe);
            else arguments = (rest + " " + safe).Trim();
        }
        return true;
    }

    public static int Open(string raw)
    {
        string exe, arguments, reason;
        if (!Plan(raw, out exe, out arguments, out reason)) { Native.Tell("This link was not opened. " + reason); return 1; }
        var start = new ProcessStartInfo(exe, arguments) { UseShellExecute = false };
        start.WorkingDirectory = Path.GetDirectoryName(exe);
        Native.Start(start);
        return 0;
    }

    // Opening the "browser" itself (no link) opens the switched-on browser.
    public static int OpenBrowser()
    {
        string browser = Browsers.Chosen(), exe, rest;
        if (browser == null || !Browsers.Split(Browsers.OpenCommand(browser), out exe, out rest)) { Native.Tell("Neither Brave nor Google Chrome is installed."); return 1; }
        Native.Start(new ProcessStartInfo(exe, rest) { UseShellExecute = false });
        return 0;
    }
}

static class Registration
{
    static string ClientKey { get { return @"Software\Clients\StartMenuInternet\" + Names.AppKey; } }

    // Registers for the current user only; Windows lists it under Settings > Default apps.
    public static int Register()
    {
        string exe = Names.Exe;
        using (var key = Hive.User.CreateSubKey(@"Software\Classes\" + Names.ProgId))
        {
            key.SetValue("", "Web link");
            using (var icon = key.CreateSubKey("DefaultIcon")) icon.SetValue("", exe + ",0");
            using (var open = key.CreateSubKey(@"shell\open\command")) open.SetValue("", "\"" + exe + "\" --single-argument %1");
        }
        using (var key = Hive.User.CreateSubKey(ClientKey))
        {
            key.SetValue("", Names.Title);
            using (var icon = key.CreateSubKey("DefaultIcon")) icon.SetValue("", exe + ",0");
            using (var open = key.CreateSubKey(@"shell\open\command")) open.SetValue("", "\"" + exe + "\"");
            using (var caps = key.CreateSubKey("Capabilities"))
            {
                caps.SetValue("ApplicationName", Names.Title);
                caps.SetValue("ApplicationDescription", "Sends each web link to Brave or Google Chrome, whichever is switched on.");
                caps.SetValue("ApplicationIcon", exe + ",0");
                using (var urls = caps.CreateSubKey("URLAssociations"))
                {
                    urls.SetValue("http", Names.ProgId);
                    urls.SetValue("https", Names.ProgId);
                }
            }
        }
        using (var apps = Hive.User.CreateSubKey(@"Software\RegisteredApplications"))
            apps.SetValue(Names.AppKey, ClientKey + @"\Capabilities");
        Native.SHChangeNotify(0x08000000, 0, IntPtr.Zero, IntPtr.Zero);
        if (!Browsers.RouterIsDefault()) MatchWindows();
        return 0;
    }

    // Links go to the browser that is the Windows default now (Brave if it is neither).
    public static void MatchWindows()
    {
        string now = Browsers.DefaultProgId("https");
        Browsers.Choose(now.StartsWith("Chrome", StringComparison.OrdinalIgnoreCase) && Browsers.Installed("Google Chrome") ? "Google Chrome" : "Brave");
    }

    // Fast switching: registers, then has "Set default" pressed for Switch Browser in Windows
    // Settings, unseen, the way a 1.x switch presses it for a browser (Switch-Browser.ps1
    // -Target). If that cannot be done, the script opens the page for the user to press it.
    // True when Switch Browser is the default afterwards.
    public static bool SetUp()
    {
        Register();
        if (Browsers.RouterIsDefault()) return true;
        using (var p = Classic.Start("-Target \"Switch Browser\"")) p.WaitForExit(90000);
        return Browsers.RouterIsDefault();
    }

    public static int Unregister()
    {
        Hive.User.DeleteSubKeyTree(@"Software\Classes\" + Names.ProgId, false);
        Hive.User.DeleteSubKeyTree(ClientKey, false);
        using (var apps = Hive.User.OpenSubKey(@"Software\RegisteredApplications", true))
            if (apps != null) apps.DeleteValue(Names.AppKey, false);
        Native.SHChangeNotify(0x08000000, 0, IntPtr.Zero, IntPtr.Zero);
        return 0;
    }
}

// The 1.8 way of switching, in Switch-Browser.ps1: used until fast switching is set up, to
// check for updates, and on uninstall to hand the default back to a browser.
static class Classic
{
    public static Process Start(string arguments)
    {
        // This program is 32-bit: Sysnative reaches the 64-bit PowerShell, as the 1.x pin used.
        // Started directly with no console window (conhost --headless, as the pin ran it, does
        // not work when started from a program).
        string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
        string system = Path.Combine(windows, Environment.Is64BitOperatingSystem && !Environment.Is64BitProcess ? "Sysnative" : "System32");
        string script = Path.Combine(Names.Folder, "Switch-Browser.ps1");
        var start = new ProcessStartInfo(Path.Combine(system, @"WindowsPowerShell\v1.0\powershell.exe"),
            "-NoProfile -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File \"" + script + "\" " + arguments);
        start.UseShellExecute = false;
        start.CreateNoWindow = true;
        start.WorkingDirectory = Names.Folder;
        return Process.Start(start);
    }
}

// Run by the uninstaller, before the app's files and data are removed.
static class Uninstall
{
    public static int Run()
    {
        if (QuietBrowsers.On) QuietBrowsers.Change(false);
        // Hand the default to the switched-on browser, so links still open after uninstall.
        if (Browsers.RouterIsDefault())
            using (var p = Classic.Start("-Target \"" + (Browsers.Chosen() ?? "Brave") + "\""))
                p.WaitForExit(60000);
        Registration.Unregister();
        return 0;
    }
}

// Points the app's own shortcuts at the icon of the switched-on browser.
static class Shortcuts
{
    public static string Icon(string browser)
    {
        string file = Path.Combine(Names.AppIcons, browser == "Brave" ? "default-is-brave.ico" : "default-is-chrome.ico");
        return File.Exists(file) ? file : null;
    }

    static object Call(object target, string name, BindingFlags kind, params object[] values)
    {
        return target.GetType().InvokeMember(name, kind, null, target, values);
    }

    // Started the moment the browser is chosen, beside the notification, so the taskbar icon
    // changes at once instead of after the notification has gone: with the chosen effect on
    // the pin (Settings), or plainly if there is none or the pin is not on the taskbar.
    // Join it before exiting.
    public static Thread UpdateSoon(string from, string to)
    {
        var work = new Thread(() =>
        {
            try
            {
                string effect = Settings.PinEffect;
                string fromIcon = Icon(from), toIcon = Icon(to);
                if (effect == "none" || fromIcon == null || toIcon == null) { Update(to); return; }
                // The pin's shortcut file is looked up while the pin is found on the taskbar:
                // where it was last time, if the icon is still there (a quick look at the
                // screen), otherwise through Windows' accessibility interface.
                List<string> pins = null;
                var lookUp = new Thread(() => { try { pins = Links(true); } catch (Exception) { } });
                lookUp.Start();
                var pin = PinEffect.RememberedPin(fromIcon);
                lookUp.Join();
                // Two Switch Browser pins (the Settings shortcut pinned too) look the same, so the
                // remembered spot is only trusted when there is one.
                if (pin.IsEmpty || pins == null || pins.Count != 1) { pin = PinEffect.FindPin(); Trace.Mark("pin-found"); }
                else Trace.Mark("pin-remembered");
                if (pin.IsEmpty || pins == null || pins.Count == 0) Update(to);
                else
                {
                    // The pin first, so the effect can end sooner; then the other shortcuts.
                    PinEffect.Play(effect, pin, fromIcon, toIcon, () => SetIcon(pins, toIcon));
                    PinEffect.Remember(pin, toIcon);
                    var others = Links(false).Where(l => !pins.Contains(l)).ToList();
                    if (others.Count > 0) SetIcon(others, toIcon);
                }
            }
            catch (Exception) { try { Update(to); } catch (Exception) { } }
        });
        work.Start();
        return work;
    }


    [ThreadStatic] static object shell;                 // a COM object belongs to the thread that made it
    static object Shell() { return shell ?? (shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"))); }

    static string PinFolder { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), @"Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar"); } }

    // The shortcuts that run Switch Browser: the taskbar pin, and unless pinOnly, the desktop
    // and Start menu ones.
    public static List<string> Links(bool pinOnly)
    {
        var folders = new List<string> { PinFolder };
        if (!pinOnly)
        {
            folders.Add(Environment.GetFolderPath(Environment.SpecialFolder.Desktop));
            folders.Add(Environment.GetFolderPath(Environment.SpecialFolder.Programs));
        }
        var links = new List<string>();
        foreach (string folder in folders.Where(Directory.Exists))
            foreach (string file in Directory.GetFiles(folder, "*.lnk"))
            {
                object link = Call(Shell(), "CreateShortcut", BindingFlags.InvokeMethod, file);
                string target = Call(link, "TargetPath", BindingFlags.GetProperty) as string;
                if (string.Equals(target, Names.Exe, StringComparison.OrdinalIgnoreCase)) links.Add(file);
            }
        return links;
    }

    // Gives the shortcuts an icon and has Windows redraw icons. Only the full refresh redraws
    // the taskbar pin (tested: asking for just the pin's file is ignored); it takes about 0.3 s.
    public static void SetIcon(IList<string> links, string icon)
    {
        foreach (string file in links)
        {
            object link = Call(Shell(), "CreateShortcut", BindingFlags.InvokeMethod, file);
            Call(link, "IconLocation", BindingFlags.SetProperty, icon + ",0");
            Call(link, "Save", BindingFlags.InvokeMethod);
        }
        Native.SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero);
    }

    public static void Update(string browser)
    {
        string icon = Icon(browser);
        if (icon == null) return;
        var links = Links(false);
        if (links.Count > 0) SetIcon(links, icon);
    }
}

static class Program
{
    // The command line after the given switch, exactly as received.
    static string After(string flag)
    {
        string line = Environment.CommandLine;
        int start = 0;
        if (line.StartsWith("\"")) start = line.IndexOf('"', 1) + 1;
        int at = line.IndexOf(" " + flag + " ", start, StringComparison.Ordinal);
        return at < 0 ? "" : line.Substring(at + flag.Length + 2);
    }

    [STAThread]
    static int Main(string[] args)
    {
        string first = args.Length > 0 ? args[0] : "";
        try
        {
            switch (first)
            {
                case "--single-argument": Trace.Mark("link"); return Links.Open(After(first));
                case "": return Links.OpenBrowser();
                case "--toggle":
                    {
                        // Until fast switching is set up, the 1.8 way (which checks for updates itself).
                        if (!Browsers.RouterIsDefault()) { Classic.Start("").Dispose(); return 0; }
                        int result = Settings.Light ? LightToggle.Run(false) : Toggle.Run(false);
                        if (result == 0) Classic.Start("-CheckUpdate").Dispose();
                        return result;
                    }
                case "--toggle-light": return LightToggle.Run(false);
                // Show a notification without switching, for measuring.
                case "--preview-rich": return Toggle.Run(true);
                case "--preview-light": return LightToggle.Run(true);
                case "--preview-pin": return PinEffect.Preview(args.Length > 1 ? args[1] : null);
                case "--settings": return SettingsApp.Run();
                // Once after an update from 1.x (run by the setup); "--whats-new show" always.
                case "--whats-new": return WhatsNew.Run(args.Length > 1 && args[1] == "show");
                // By the setup: browsers stop asking to be default (asks for admin if Windows needs it).
                case "--quiet-browsers-on": return QuietBrowsers.On || QuietBrowsers.Change(true) ? 0 : 1;
                // Run elevated by QuietBrowsers.Change: on|off, the user's SID, the record file.
                case "--quiet-browsers": return QuietBrowsers.Apply(args[1] == "on", args[2], args[3]);
                case "--set-up": return Registration.SetUp() ? 0 : 1;
                case "--uninstall": return Uninstall.Run();
                case "--register": return Registration.Register();
                case "--unregister": return Registration.Unregister();
                case "--status":
                    Console.WriteLine("switched on: " + (Browsers.Chosen() ?? "none"));
                    Console.WriteLine("router is the Windows default: " + Browsers.RouterIsDefault());
                    return 0;
                case "--dry-run":
                    {
                        string exe, arguments, reason;
                        if (Links.Plan(After(first), out exe, out arguments, out reason)) { Console.WriteLine("open: \"" + exe + "\" " + arguments); return 0; }
                        Console.WriteLine("refused: " + reason);
                        return 1;
                    }
                default:
                    // A link given as a plain argument (not how Windows calls it).
                    return Links.Open(args[0]);
            }
        }
        catch (Exception error)
        {
            // The whole error, for finding the cause (the box shows only its message).
            try { Directory.CreateDirectory(Names.Data); File.WriteAllText(Path.Combine(Names.Data, "last-error.txt"), DateTime.Now.ToString("s") + " " + string.Join(" ", args) + Environment.NewLine + error); }
            catch { }
            Native.Tell(error.Message);
            return 2;
        }
    }
}
