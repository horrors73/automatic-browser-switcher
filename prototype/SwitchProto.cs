// Throwaway prototype: one browser switch as a compiled program, to compare memory and
// time with the PowerShell app. It reads the app's saved icons but never touches the
// pin, the shortcuts, the icons or the update check. Do not release it.
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;
using Microsoft.Win32;

static class SwitchWin
{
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
    static Timer watchdog;

    public static void Watch(int milliseconds)
    {
        watchdog = new Timer(state =>
        {
            holding = false;
            if (Window != IntPtr.Zero) PostMessage(Window, 0x0010, IntPtr.Zero, IntPtr.Zero);
            Environment.Exit(2);
        }, null, milliseconds, Timeout.Infinite);
    }

    public static void Unwatch() { if (watchdog != null) watchdog.Dispose(); }

    // Same as the script: keeps the Settings window fully transparent until Close.
    public static void Hold()
    {
        Window = IntPtr.Zero;
        holding = true;
        thread = new Thread(() =>
        {
            while (holding)
            {
                IntPtr h = FindWindow("ApplicationFrameWindow", "Settings");
                if (h != IntPtr.Zero)
                {
                    int style = GetWindowLong(h, ExStyle);
                    if (h != Window) originalStyle = style & ~(Layered | ClickThrough);
                    if ((style & (Layered | ClickThrough)) != (Layered | ClickThrough))
                    {
                        SetWindowLong(h, ExStyle, style | Layered | ClickThrough);
                        SetLayeredWindowAttributes(h, 0, 0, 2);
                    }
                    if (IsIconic(h)) ShowWindow(h, 4);
                    Window = h;
                }
                Thread.Sleep(1);
            }
        });
        thread.IsBackground = true;
        thread.Start();
    }

    public static void Close()
    {
        holding = false;
        if (thread != null) thread.Join();
        if (Window == IntPtr.Zero) return;
        PostMessage(Window, 0x0010, IntPtr.Zero, IntPtr.Zero);
        for (int i = 0; i < 150 && IsWindow(Window); i++) Thread.Sleep(10);
        if (IsWindow(Window))
        {
            SetLayeredWindowAttributes(Window, 0, 255, 2);
            SetWindowLong(Window, ExStyle, originalStyle);
        }
        Window = IntPtr.Zero;
    }
}

// The notification from Banner.ps1. The XAML is taken from that file at build time.
class Card
{
    public readonly Window Window;
    double target;

    public Card()
    {
        using (var xaml = Assembly.GetExecutingAssembly().GetManifestResourceStream("card.xaml"))
            Window = (Window)XamlReader.Load(xaml);
        Window.Title = "Switch Browser";
        Window.SizeChanged += (s, e) =>
        {
            var area = SystemParameters.WorkArea;
            Window.Left = area.Left + (area.Width - Window.ActualWidth) / 2;
        };
        Window.Top = SystemParameters.WorkArea.Top;
    }

    T Find<T>(string name) { return (T)Window.FindName(name); }

    static DoubleAnimation To(double value, int ms, IEasingFunction ease = null, int delay = 0)
    {
        var a = new DoubleAnimation();
        a.To = value;
        a.Duration = new Duration(TimeSpan.FromMilliseconds(ms));
        a.BeginTime = TimeSpan.FromMilliseconds(delay);
        a.EasingFunction = ease;
        return a;
    }

    static DoubleAnimationUsingKeyFrames Frames(params double[] pairs)
    {
        var a = new DoubleAnimationUsingKeyFrames();
        a.FillBehavior = FillBehavior.Stop;
        var ease = new SineEase { EasingMode = EasingMode.EaseInOut };
        for (int i = 0; i < pairs.Length; i += 2)
            a.KeyFrames.Add(new EasingDoubleKeyFrame(pairs[i + 1], KeyTime.FromTimeSpan(TimeSpan.FromMilliseconds(pairs[i])), ease));
        return a;
    }

    public void Set(string title, string detail, string state)
    {
        var card = Find<Border>("Card");
        card.Width = 280;
        var content = Find<DockPanel>("Content");
        content.Width = card.Width - 2 - content.Margin.Left - content.Margin.Right;
        Find<TextBlock>("Title").Text = title;
        Find<TextBlock>("Detail").Text = detail;
        if (state == "done")
        {
            var brush = new LinearGradientBrush();
            brush.EndPoint = new Point(1, 0);
            string[] colours = { "#EA4335", "#FBBC05", "#34A853", "#4285F4" };
            double[] stops = { 0, 0.33, 0.66, 1 };
            for (int i = 0; i < 4; i++)
                brush.GradientStops.Add(new GradientStop((Color)ColorConverter.ConvertFromString(colours[i]), stops[i]));
            card.BorderBrush = brush;
        }
        if (state == "fail")
        {
            card.BorderBrush = (Brush)new BrushConverter().ConvertFromString("#E0EA4335");
            card.RenderTransform.BeginAnimation(TranslateTransform.XProperty,
                Frames(0, 0, 70, -10, 150, 9, 230, -7, 310, 5, 390, -2, 460, 0));
        }
    }

    static BitmapFrame Picture(string iconFile)
    {
        var decoder = BitmapDecoder.Create(new Uri(iconFile), BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
        return decoder.Frames.FirstOrDefault(f => f.PixelWidth == 64);
    }

    public void SetToggle(string fromIcon, string toIcon, bool toRight)
    {
        Find<Image>("From").Source = Picture(fromIcon);
        Find<Image>("To").Source = Picture(toIcon);
        Find<DockPanel>("Content").Margin = new Thickness(48, 7, 48, 7);
        Find<TextBlock>("Title").TextAlignment = TextAlignment.Center;
        Find<TextBlock>("Detail").TextAlignment = TextAlignment.Center;
        double travel = 280 - 38 - 8 - 2;
        var knob = Find<Grid>("Knob");
        knob.Visibility = Visibility.Visible;
        ((TranslateTransform)knob.RenderTransform).X = toRight ? 0 : travel;
        target = toRight ? travel : 0;
    }

    public void MoveToggle()
    {
        var knob = Find<Grid>("Knob");
        var ease = new CubicEase { EasingMode = EasingMode.EaseInOut };
        knob.RenderTransform.BeginAnimation(TranslateTransform.XProperty, To(target, 700, ease));

        var face = Find<Grid>("Face").RenderTransform;
        face.BeginAnimation(ScaleTransform.ScaleXProperty, Frames(0, 1, 150, 0.9, 380, 1.45, 640, 1, 740, 0.84, 860, 1.07, 960, 1));
        face.BeginAnimation(ScaleTransform.ScaleYProperty, Frames(0, 1, 150, 1.06, 380, 0.76, 640, 1, 740, 1.12, 860, 0.95, 960, 1));

        bool toRight = target > 0;
        ((ScaleTransform)Find<Canvas>("Tail").RenderTransform).ScaleX = toRight ? 1 : -1;
        var water = Find<System.Windows.Shapes.Path>("Water");
        water.BeginAnimation(UIElement.OpacityProperty, Frames(0, 0, 130, 1, 660, 1, 860, 0));
        water.RenderTransform.BeginAnimation(ScaleTransform.ScaleXProperty, Frames(0, 0.4, 150, 0.7, 370, 1.5, 560, 1.15, 700, 0.4, 860, 0.3));
        water.RenderTransform.BeginAnimation(ScaleTransform.ScaleYProperty, Frames(0, 0.9, 150, 1.05, 370, 0.82, 700, 1.1, 860, 0.9));

        double travel = Find<Border>("Card").Width - 48;
        for (int i = 1; i <= 3; i++)
        {
            var drop = Find<Ellipse>("Drop" + i);
            double share = 0.18 + 0.2 * (i - 1);
            if (!toRight) share = 1 - share;
            Canvas.SetLeft(drop, 4 + 19 + travel * share - drop.Width / 2);
            int start = 210 + 90 * (i - 1);
            drop.BeginAnimation(UIElement.OpacityProperty, Frames(0, 0, start, 0, start + 60, 1, start + 460, 0));
            drop.RenderTransform.BeginAnimation(TranslateTransform.YProperty, Frames(0, 0, start, 0, start + 460, 15));
        }

        var ring = Find<Ellipse>("Ring");
        ring.BeginAnimation(UIElement.OpacityProperty, Frames(0, 0, 640, 0, 700, 0.9, 1150, 0));
        ring.RenderTransform.BeginAnimation(ScaleTransform.ScaleXProperty, Frames(0, 1, 640, 1, 1150, 1.7));
        ring.RenderTransform.BeginAnimation(ScaleTransform.ScaleYProperty, Frames(0, 1, 640, 1, 1150, 1.7));

        Find<Image>("From").BeginAnimation(UIElement.OpacityProperty, To(0, 300, null, 200));
        Find<Image>("To").BeginAnimation(UIElement.OpacityProperty, To(1, 300, null, 200));
        Find<StackPanel>("Words").BeginAnimation(UIElement.OpacityProperty, Frames(0, 0, 520, 0, 860, 1));
    }

    public void Wait(int ms = 50)
    {
        var clock = Stopwatch.StartNew();
        do
        {
            var idle = Window.Dispatcher.BeginInvoke(DispatcherPriority.Background, new Action(() => { }));
            if (idle.Wait(TimeSpan.FromMilliseconds(40)) != DispatcherOperationStatus.Completed) idle.Abort();
            Thread.Sleep(8);
        } while (clock.ElapsedMilliseconds < ms);
    }

    public void Show()
    {
        var card = Find<Border>("Card");
        var slide = (TranslateTransform)card.RenderTransform;
        slide.Y = -100;
        Window.Show();
        slide.BeginAnimation(TranslateTransform.YProperty, To(0, 560, new BounceEase { Bounces = 2, Bounciness = 4 }));
        double width = card.Width;
        card.BeginAnimation(FrameworkElement.WidthProperty, Frames(0, 48, 440, 48, 700, width + 9, 820, width));
        Find<DockPanel>("Content").BeginAnimation(UIElement.OpacityProperty, Frames(0, 0, 600, 0, 860, 1));
        var knob = (TranslateTransform)Find<Grid>("Knob").RenderTransform;
        if (knob.X > 0)
        {
            double x = knob.X;
            knob.BeginAnimation(TranslateTransform.XProperty, Frames(0, 0, 440, 0, 700, x + 9, 820, x));
        }
    }

    public void Close()
    {
        if (Window.IsVisible)
        {
            var card = Find<Border>("Card");
            Find<DockPanel>("Content").BeginAnimation(UIElement.OpacityProperty, To(0, 120));
            var fold = new CubicEase { EasingMode = EasingMode.EaseIn };
            card.BeginAnimation(FrameworkElement.WidthProperty, To(48, 260, fold));
            Find<Grid>("Knob").RenderTransform.BeginAnimation(TranslateTransform.XProperty, To(0, 260, fold));
            card.RenderTransform.BeginAnimation(TranslateTransform.YProperty,
                To(-100, 300, new BackEase { EasingMode = EasingMode.EaseIn, Amplitude = 0.5 }, 240));
            Wait(560);
        }
        Window.Close();
    }
}

static class Program
{
    static string DefaultProgId()
    {
        const string root = @"Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\";
        foreach (var path in new[] { root + @"UserChoiceLatest\ProgId", root + "UserChoice" })
            using (var key = Registry.CurrentUser.OpenSubKey(path))
                if (key != null && key.GetValue("ProgId") != null) return (string)key.GetValue("ProgId");
        return "";
    }

    [STAThread]
    static int Main()
    {
        // The same lock as the app, so the two never switch at once.
        var mutex = new Mutex(false, @"Local\AutomaticBrowserSwitcher");
        try { if (!mutex.WaitOne(0)) return 0; }
        catch (AbandonedMutexException) { }

        SwitchWin.Watch(45000);
        var card = new Card();
        try
        {
            bool toChrome = DefaultProgId().StartsWith("Brave");
            string name = toChrome ? "Google Chrome" : "Brave";
            string brief = toChrome ? "Chrome" : "Brave";
            string folder = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "AutomaticBrowserSwitcher");
            string brave = System.IO.Path.Combine(folder, "default-is-brave.ico");
            string chrome = System.IO.Path.Combine(folder, "default-is-chrome.ico");
            if (File.Exists(brave) && File.Exists(chrome))
                card.SetToggle(toChrome ? brave : chrome, toChrome ? chrome : brave, toChrome);
            card.Set("Switching to " + brief, "A few seconds", "busy");
            card.Show();
            card.Wait(900);

            SwitchWin.Hold();
            Process.Start("ms-settings:defaultapps?registeredAppMachine=" + Uri.EscapeDataString(name));

            var clock = Stopwatch.StartNew();
            while (SwitchWin.Window == IntPtr.Zero && clock.ElapsedMilliseconds < 8000) card.Wait(30);
            if (SwitchWin.Window == IntPtr.Zero) throw new Exception("The Settings window did not open.");
            var byId = new PropertyCondition(AutomationElement.AutomationIdProperty,
                "SystemSettings_DefaultApps_DefaultBrowserWithPinToStartAndTaskbarAction_Button");
            var window = AutomationElement.FromHandle(SwitchWin.Window);

            AutomationElement button = null;
            clock.Restart();
            while (button == null && clock.ElapsedMilliseconds < 12000)
            {
                card.Wait(200);
                var found = window.FindFirst(TreeScope.Descendants, byId);
                if (found != null && found.Current.IsEnabled &&
                    found.Current.Name.IndexOf(name, StringComparison.OrdinalIgnoreCase) >= 0) button = found;
            }
            if (button == null) throw new Exception("Could not find the 'Set default' button for " + name + ".");

            // Pressed on another thread, as in the script, to avoid the two waiting on each other.
            var pattern = (InvokePattern)button.GetCurrentPattern(InvokePattern.Pattern);
            Task.Run(new Action(pattern.Invoke));

            for (int i = 0; i < 20 && !DefaultProgId().StartsWith(brief); i++) card.Wait(250);
            if (!DefaultProgId().StartsWith(brief)) throw new Exception("The default did not change to " + name + ".");

            SwitchWin.Close();
            card.MoveToggle();
            card.Set(brief + " is default", "Links open in " + brief, "done");
            card.Wait(2000);
            card.Close();
            return 0;
        }
        catch (Exception error)
        {
            try { SwitchWin.Close(); } catch { }
            card.Set("Not switched", error.Message, "fail");
            if (!card.Window.IsVisible) card.Show();
            card.Wait(8000);
            card.Window.Close();
            return 1;
        }
        finally
        {
            SwitchWin.Unwatch();
            mutex.ReleaseMutex();
        }
    }
}
