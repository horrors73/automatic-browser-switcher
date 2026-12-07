// The Settings window (opened from the notification or the Start menu) and the What's new
// window (shown once after an update from 1.x). WPF, because they are opened rarely and have
// real controls; their memory is freed when they close.
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media.Imaging;
using Microsoft.Win32;

static class Dialogs
{
    public const string Repo = "horrors73/automatic-browser-switcher";

    // Loads one of the window layouts built into this program, with dragging, Close and Esc.
    public static Window Load(string resource)
    {
        Window window;
        using (var xaml = Assembly.GetExecutingAssembly().GetManifestResourceStream(resource))
            window = (Window)XamlReader.Load(xaml);
        ((Grid)window.FindName("TitleBar")).MouseLeftButtonDown += (s, e) => window.DragMove();
        var close = (Button)window.FindName("CloseButton");
        close.Content = "\u2715";
        close.Click += (s, e) => window.Close();
        window.KeyDown += (s, e) => { if (e.Key == Key.Escape) window.Close(); };
        string icon = Shortcuts.Icon(Browsers.Chosen() ?? "Brave");
        if (icon != null) ((Image)window.FindName("Logo")).Source = Picture(icon);
        // Started from a click elsewhere: come to the front (briefly topmost, as Windows
        // otherwise keeps a newly started window behind the one in use).
        window.ContentRendered += (s, e) => { window.Topmost = true; window.Activate(); window.Topmost = false; };
        return window;
    }

    // Runs a window as the only one of its kind.
    public static int RunAlone(string name, Func<Window> make)
    {
        var mutex = new Mutex(false, @"Local\AutomaticBrowserSwitcher" + name);
        try { if (!mutex.WaitOne(0)) return 0; }        // already open
        catch (AbandonedMutexException) { }
        try { new Application().Run(make()); return 0; }
        finally { mutex.ReleaseMutex(); }
    }

    static BitmapFrame Picture(string iconFile)
    {
        var decoder = BitmapDecoder.Create(new Uri(iconFile), BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
        return decoder.Frames.OrderBy(f => Math.Abs(f.PixelWidth - 48)).First();
    }

    public static void Open(string target) { Process.Start(target).Dispose(); }

    // The installed app's uninstall entry (version, folder).
    public static string AppValue(string name)
    {
        using (var key = Hive.User.OpenSubKey(@"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}_is1"))
            return key == null ? null : key.GetValue(name) as string;
    }
}

static class SettingsApp
{
    [MethodImpl(MethodImplOptions.NoInlining)]
    public static int Run()
    {
        return Dialogs.RunAlone("Settings", () => { var w = Dialogs.Load("settings.xaml"); new SettingsView(w); return w; });
    }

    class SettingsView
    {
        readonly Window w;
        T Find<T>(string name) { return (T)w.FindName(name); }

        public SettingsView(Window window)
        {
            w = window;
            // Notification choices: saved the moment they are picked.
            Pick("StyleAuto", Settings.Style == "auto", () => Settings.Set("style", "auto"));
            Pick("StyleRich", Settings.Style == "rich", () => Settings.Set("style", "rich"));
            Pick("StyleLight", Settings.Style == "light", () => Settings.Set("style", "light"));
            Pick("PlaceCentre", !Settings.AtRight, () => Settings.Set("position", "center"));
            Pick("PlaceRight", Settings.AtRight, () => Settings.Set("position", "right"));
            Pick("Stay3", Settings.ShowMs == 3000, () => Settings.Set("seconds", "3"));
            Pick("Stay5", Settings.ShowMs == 5000, () => Settings.Set("seconds", "5"));
            Pick("Stay8", Settings.ShowMs == 8000, () => Settings.Set("seconds", "8"));
            Find<Button>("TryButton").Click += (s, e) =>
                Process.Start(Names.Exe, Settings.Light ? "--preview-light" : "--preview-rich").Dispose();

            Find<Button>("FastSetUp").Click += (s, e) =>
            {
                Registration.SetUp();
                Find<TextBlock>("FastNote").Text = "Windows Settings is open: press \"Set default\" for Switch Browser, then come back here.";
            };
            Find<Button>("QuietSetUp").Click += (s, e) =>
            {
                var button = Find<Button>("QuietSetUp");
                button.IsEnabled = false;
                bool done = QuietBrowsers.Change(true);
                button.IsEnabled = true;
                Refresh();
                if (!done) Find<TextBlock>("QuietNote").Text = "Not set up: Windows' permission was not given.";
            };
            Find<Button>("CheckNow").Click += (s, e) => CheckForUpdate();
            Find<Button>("WhatsNewLink").Click += (s, e) => Process.Start(Names.Exe, "--whats-new show").Dispose();
            Find<Button>("TermsLink").Click += (s, e) => OpenTerms();
            Find<Button>("PrivacyLink").Click += (s, e) => MessageBox.Show(w,
                "Fast switching sends every web link through Switch Browser, which passes it straight to Brave or Chrome. " +
                "Links are never saved, logged or sent anywhere.\n\nSwitch Browser saves only which browser is switched on, " +
                "its icons and these settings, in your own user folder. Checking for updates asks GitHub for the latest " +
                "version number; nothing about you is sent.",
                "Privacy", MessageBoxButton.OK, MessageBoxImage.Information);
            Find<Button>("NotesLink").Click += (s, e) => Dialogs.Open("https://github.com/" + Dialogs.Repo + "/blob/main/CHANGELOG.md");

            Find<TextBlock>("VersionText").Text = "Version " + (Dialogs.AppValue("DisplayVersion") ?? Names.Version);
            // Windows' own state can change while the window is open (Settings, permissions),
            // so it is read again whenever the window comes back to the front.
            w.Activated += (s, e) => Refresh();
            Refresh();
        }

        void Pick(string name, bool chosen, Action save)
        {
            var choice = Find<RadioButton>(name);
            choice.IsChecked = chosen;
            choice.Checked += (s, e) => save();
        }

        void Refresh()
        {
            bool fast = Browsers.RouterIsDefault();
            Find<Button>("FastSetUp").Visibility = fast ? Visibility.Collapsed : Visibility.Visible;
            Find<TextBlock>("FastNote").Text = fast
                ? "On: switching takes about 0.1 s. Links pass through Switch Browser to your browser; they are never saved or sent."
                : "Not set up yet, so switching uses Windows Settings and takes a few seconds. Press Set up, then \"Set default\" for Switch Browser.";
            bool quiet = QuietBrowsers.On;
            Find<Button>("QuietSetUp").Visibility = quiet ? Visibility.Collapsed : Visibility.Visible;
            Find<TextBlock>("QuietNote").Text = quiet
                ? "Brave, Chrome, Edge and Firefox don't ask; they show \"Managed by your organization\". Part of Switch Browser, removed when you uninstall it."
                : "Not set up yet: Windows asks for admin permission once.";
        }

        void CheckForUpdate()
        {
            var button = Find<Button>("CheckNow");
            var note = Find<TextBlock>("UpdateNote");
            button.IsEnabled = false;
            note.Text = "Checking...";
            string installed = Dialogs.AppValue("DisplayVersion");
            ThreadPool.QueueUserWorkItem(_ =>
            {
                string text;
                try
                {
                    ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;     // TLS 1.2
                    using (var web = new WebClient())
                    {
                        web.Headers[HttpRequestHeader.UserAgent] = "AutomaticBrowserSwitcher";
                        string json = web.DownloadString("https://api.github.com/repos/" + Dialogs.Repo + "/releases/latest");
                        var tag = Regex.Match(json, "\"tag_name\"\\s*:\\s*\"v?([^\"]+)\"");
                        Version latest, have;
                        if (!tag.Success || !Version.TryParse(tag.Groups[1].Value, out latest)) text = "Could not read the latest version.";
                        else if (installed == null || !Version.TryParse(installed, out have)) text = "Latest is " + latest + ".";
                        else if (latest > have) text = latest + " is available. The app offers it after your next switch.";
                        else text = "Up to date: " + have + " is the latest.";
                    }
                }
                catch (Exception) { text = "Could not reach GitHub. Try again later."; }
                w.Dispatcher.BeginInvoke(new Action(() => { note.Text = text; button.IsEnabled = true; }));
            });
        }

        void OpenTerms()
        {
            string folder = Dialogs.AppValue("InstallLocation");
            string terms = folder == null ? null : Path.Combine(folder, "TERMS.txt");
            if (terms != null && File.Exists(terms)) Dialogs.Open(terms);
            else Dialogs.Open("https://github.com/" + Dialogs.Repo + "/blob/main/setup/TERMS.txt");
        }
    }
}

// Shown once after an update from 1.x: what changed, and the one step to set it up.
static class WhatsNew
{
    [MethodImpl(MethodImplOptions.NoInlining)]
    public static int Run(bool always)
    {
        if (!always && Settings.Get("seen", "") == Names.Version) return 0;
        return Dialogs.RunAlone("WhatsNew", () =>
        {
            var w = Dialogs.Load("whatsnew.xaml");
            Func<string, FrameworkElement> find = name => (FrameworkElement)w.FindName(name);
            bool fast = Browsers.RouterIsDefault(), quiet = QuietBrowsers.On;
            if (fast)
            {
                find("FastStep").Visibility = Visibility.Collapsed;
                ((TextBlock)find("FastText")).Text = "Set up: switching takes about 0.1 s, without opening Windows Settings. " +
                    "Links pass through Switch Browser straight to Brave or Chrome; they are never saved or sent.";
            }
            var setUp = (Button)find("SetUpButton");
            if (fast && quiet) { setUp.Content = "Done"; find("LaterButton").Visibility = Visibility.Collapsed; }
            // Seen, whichever way it is closed.
            w.Closed += (s, e) => Settings.Set("seen", Names.Version);
            ((Button)find("LaterButton")).Click += (s, e) => w.Close();
            setUp.Click += (s, e) =>
            {
                setUp.IsEnabled = false;
                if (!quiet) QuietBrowsers.Change(true);
                if (!fast) Registration.SetUp();
                w.Close();
            };
            return w;
        });
    }
}
