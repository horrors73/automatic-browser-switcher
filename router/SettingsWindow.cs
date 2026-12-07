// EXPERIMENT - never release from this branch.
// The Settings window, opened from the notification's gear or the Start menu shortcut.
// WPF, because it is opened rarely and has real controls; its memory is freed on close.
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

static class SettingsApp
{
    const string Repo = "horrors73/automatic-browser-switcher";

    [MethodImpl(MethodImplOptions.NoInlining)]
    public static int Run()
    {
        var mutex = new Mutex(false, @"Local\AutomaticBrowserSwitcherRouterTestSettings");
        try { if (!mutex.WaitOne(0)) return 0; }        // already open
        catch (AbandonedMutexException) { }
        try
        {
            Window window;
            using (var xaml = Assembly.GetExecutingAssembly().GetManifestResourceStream("settings.xaml"))
                window = (Window)XamlReader.Load(xaml);
            new SettingsView(window);
            new Application().Run(window);
            return 0;
        }
        finally { mutex.ReleaseMutex(); }
    }

    class SettingsView
    {
        readonly Window w;
        T Find<T>(string name) { return (T)w.FindName(name); }

        public SettingsView(Window window)
        {
            w = window;
            Find<Grid>("TitleBar").MouseLeftButtonDown += (s, e) => w.DragMove();
            Find<Button>("CloseButton").Content = "\u2715";
            Find<Button>("CloseButton").Click += (s, e) => w.Close();
            w.KeyDown += (s, e) => { if (e.Key == Key.Escape) w.Close(); };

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

            // Checked/Unchecked (not Click) so keyboard and accessibility tools work too; ignored while
            // Refresh sets them to the real state.
            Find<CheckBox>("Fast").Checked += (s, e) => { if (!refreshing) FastClicked(); };
            Find<CheckBox>("Fast").Unchecked += (s, e) => { if (!refreshing) FastClicked(); };
            Find<CheckBox>("Quiet").Checked += (s, e) => { if (!refreshing) QuietClicked(); };
            Find<CheckBox>("Quiet").Unchecked += (s, e) => { if (!refreshing) QuietClicked(); };
            Find<Button>("CheckNow").Click += (s, e) => CheckForUpdate();
            Find<Button>("TermsLink").Click += (s, e) => OpenTerms();
            Find<Button>("PrivacyLink").Click += (s, e) => MessageBox.Show(w,
                "Fast switching sends every web link through this switcher, which passes it straight to Brave or Chrome. " +
                "Links are never saved, logged or sent anywhere.\n\nThe only thing the switcher saves is which browser is switched on, " +
                "and these settings, in your own user folder. Checking for updates asks GitHub for the latest version number; nothing about you is sent.",
                "Privacy", MessageBoxButton.OK, MessageBoxImage.Information);
            Find<Button>("NotesLink").Click += (s, e) => Open("https://github.com/" + Repo + "/blob/main/CHANGELOG.md");

            Find<TextBlock>("VersionText").Text = "App " + (AppValue("DisplayVersion") ?? "not installed") +
                ", router test build " + File.GetLastWriteTime(Names.Exe).ToString("yyyy-MM-dd");
            string icon = Shortcuts.Icon(Browsers.Chosen() ?? "Brave");
            if (icon != null) Find<Image>("Logo").Source = Picture(icon);

            // Windows' own state can change while the window is open (Settings, the browsers), so it is read again on return.
            // Opened from a click on the notification: come to the front (briefly topmost, as Windows
            // otherwise keeps a newly started window behind the one in use).
            w.ContentRendered += (s, e) => { w.Topmost = true; w.Activate(); w.Topmost = false; };
            w.Activated += (s, e) => Refresh();
            Refresh();
        }

        void Pick(string name, bool chosen, Action save)
        {
            var choice = Find<RadioButton>(name);
            choice.IsChecked = chosen;
            choice.Checked += (s, e) => save();
        }

        bool refreshing;
        void Refresh()
        {
            refreshing = true;
            try { RefreshNow(); } finally { refreshing = false; }
        }

        void RefreshNow()
        {
            bool fast = Browsers.RouterIsDefault();
            Find<CheckBox>("Fast").IsChecked = fast;
            Find<TextBlock>("FastNote").Text = fast
                ? "On: links pass through the switcher, which never saves or sends them. Switching takes about 0.1 s."
                : "Off: Windows sends links straight to the browser. Turn on to switch without opening Settings.";
            bool quiet = QuietBrowsers.On;
            Find<CheckBox>("Quiet").IsChecked = quiet;
            Find<TextBlock>("QuietNote").Text = quiet
                ? "On for Brave, Chrome, Edge and Firefox. Restart a browser for it to take effect. They show \"Managed by your organization\"."
                : "Needs admin once. Brave, Chrome and Edge then show \"Managed by your organization\".";
        }

        // Only Windows Settings can change the default browser, so this opens it at the right page.
        void FastClicked()
        {
            bool wantOn = Find<CheckBox>("Fast").IsChecked == true;
            string page = wantOn
                ? "ms-settings:defaultapps?registeredAppUser=" + Names.AppKey
                : "ms-settings:defaultapps?registeredAppMachine=" + Uri.EscapeDataString(Browsers.Chosen() ?? "Brave");
            Process.Start(page).Dispose();
            Refresh();       // shows the real state until Settings has been used
            Find<TextBlock>("FastNote").Text = wantOn
                ? "Settings is open: press \"Set default\" for Switch Browser (router test), then come back here."
                : "Settings is open: press \"Set default\" for " + (Browsers.Chosen() ?? "Brave") + ", then come back here.";
        }

        void QuietClicked()
        {
            bool wantOn = Find<CheckBox>("Quiet").IsChecked == true;
            var box = Find<CheckBox>("Quiet");
            box.IsEnabled = false;
            bool done = QuietBrowsers.Change(wantOn);
            box.IsEnabled = true;
            Refresh();
            if (!done) Find<TextBlock>("QuietNote").Text = "Not changed: Windows' permission was not given.";
        }

        void CheckForUpdate()
        {
            var button = Find<Button>("CheckNow");
            var note = Find<TextBlock>("UpdateNote");
            button.IsEnabled = false;
            note.Text = "Checking...";
            string installed = AppValue("DisplayVersion");
            ThreadPool.QueueUserWorkItem(_ =>
            {
                string text;
                try
                {
                    ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;     // TLS 1.2
                    using (var web = new WebClient())
                    {
                        web.Headers[HttpRequestHeader.UserAgent] = "AutomaticBrowserSwitcher";
                        string json = web.DownloadString("https://api.github.com/repos/" + Repo + "/releases/latest");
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
            string folder = AppValue("InstallLocation");
            string terms = folder == null ? null : Path.Combine(folder, "TERMS.txt");
            if (terms != null && File.Exists(terms)) Process.Start(terms).Dispose();
            else Open("https://github.com/" + Repo + "/blob/main/setup/TERMS.txt");
        }

        static void Open(string url) { Process.Start(url).Dispose(); }

        // The installed app's uninstall entry (version, folder).
        static string AppValue(string name)
        {
            using (var key = Hive.User.OpenSubKey(@"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}_is1"))
                return key == null ? null : key.GetValue(name) as string;
        }

        static BitmapFrame Picture(string iconFile)
        {
            var decoder = BitmapDecoder.Create(new Uri(iconFile), BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
            return decoder.Frames.OrderBy(f => Math.Abs(f.PixelWidth - 48)).First();
        }
    }
}
