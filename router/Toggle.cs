// EXPERIMENT - never release from this branch.
// The switch: flips the saved choice at once, then shows the same capsule as the app.
// Kept in its own file and class, so that opening a link never loads the window code.
using System;
using System.Diagnostics;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;

static class Toggle
{
    [MethodImpl(MethodImplOptions.NoInlining)]
    // preview: show the capsule without switching anything (for measuring).
    public static int Run(bool preview)
    {
        var mutex = new Mutex(false, @"Local\AutomaticBrowserSwitcherRouterTest");
        try { if (!mutex.WaitOne(0)) return 0; }
        catch (AbandonedMutexException) { }
        try
        {
            Trace.Mark("start");
            var card = new Card();
            string from = Browsers.Chosen();
            string problem = null;
            if (preview) { }
            else if (!Browsers.RouterIsDefault()) problem = "The router is not your default browser";
            else if (from == null || !Browsers.Installed(Browsers.Other(from))) problem = "Brave and Chrome are not both installed";
            if (problem != null)
            {
                card.Set(problem, "Click to open Settings", "fail");
                bool clicked = false;
                card.Window.MouseLeftButtonUp += (s, e) => clicked = true;
                card.Show();
                var clock = Stopwatch.StartNew();
                while (!clicked && clock.ElapsedMilliseconds < 10000) card.Wait(100);
                card.Close();
                if (clicked) Process.Start("ms-settings:defaultapps?registeredAppUser=" + Names.AppKey).Dispose();
                return 1;
            }

            // The switch itself.
            if (preview) from = Browsers.Other(from ?? "Google Chrome");
            string to = Browsers.Other(from);
            if (!preview) { Browsers.Choose(to); Trace.Mark("switched"); }

            string fromIcon = Shortcuts.Icon(from), toIcon = Shortcuts.Icon(to);
            if (fromIcon != null && toIcon != null) card.SetToggle(fromIcon, toIcon, to != "Brave");
            card.AddGear(to != "Brave");
            card.Set("Switching to " + Browsers.Short(to), "One moment", "busy");
            card.Show();
            var onScreen = Stopwatch.StartNew();
            card.Wait(650);
            card.MoveToggle();
            card.Set("Switched to " + Browsers.Short(to), "Links now open in " + Browsers.Short(to), "done");
            Trace.Mark("shown");
            // A click anywhere on it opens Settings.
            card.Window.Cursor = Cursors.Hand;
            card.Window.MouseLeftButtonUp += (s, e) => card.GearClicked = true;
            // On screen for Settings.ShowMs in all, including the 560 ms close; the time stops while the
            // pointer is over it, and a click ends it.
            long shown = onScreen.ElapsedMilliseconds, last = shown;
            while (shown < Settings.ShowMs - 560 && !card.GearClicked)
            {
                card.Wait(50);
                long now = onScreen.ElapsedMilliseconds;
                if (!card.Window.IsMouseOver) shown += now - last;
                last = now;
            }
            card.Close();
            if (card.GearClicked) { Trace.Mark("gear"); LightToggle.OpenSettings(); }
            Trace.Mark(card.FrameReport());
            if (!preview) Shortcuts.Update(to);
            Trace.Mark("done");
            return 0;
        }
        finally { mutex.ReleaseMutex(); }
    }
}

// The capsule from Banner.ps1, ported from the compiled prototype. Its XAML is taken
// from Banner.ps1 at build time.
class Card
{
    public readonly Window Window;
    double target;

    public Card()
    {
        using (var xaml = Assembly.GetExecutingAssembly().GetManifestResourceStream("card.xaml"))
            Window = (Window)XamlReader.Load(xaml);
        Window.Title = "Switch Browser";
        // Same place as the Light card: top centre as high as before (the capsule 8 below the top of the
        // screen area), top right below a maximised window's title bar.
        // The capsule sits 8 below the window's top and 16 in from its sides.
        bool atRight = Settings.AtRight;
        Window.SizeChanged += (s, e) =>
        {
            var area = SystemParameters.WorkArea;
            Window.Left = atRight ? area.Right - Window.ActualWidth + 12 : area.Left + (area.Width - Window.ActualWidth) / 2;
        };
        Window.Top = SystemParameters.WorkArea.Top + (atRight ? Placement.TitleBar() / Placement.Scale() + 6 - 8 : 0);
        // For measuring: when it first appears, and the frames of the first 1.8 s of movement.
        Window.ContentRendered += (s, e) => { Trace.Mark("visible"); shownAt = Stopwatch.StartNew(); };
        CompositionTarget.Rendering += (s, e) =>
        {
            if (shownAt == null || shownAt.ElapsedMilliseconds > 1800) return;
            long now = shownAt.ElapsedTicks;
            if (lastFrame > 0)
            {
                frames++;
                double gap = (now - lastFrame) * 1000.0 / Stopwatch.Frequency;
                if (gap > worst) worst = gap;
            }
            lastFrame = now;
        };
    }

    Stopwatch shownAt;
    long lastFrame;
    int frames;
    double worst;
    public string FrameReport()
    {
        return "frames " + frames + " worst " + worst.ToString("0.0", System.Globalization.CultureInfo.InvariantCulture);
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

    public bool GearClicked;
    Button gear;

    // The Settings button, at the end the icon does not land on. It appears with the words.
    // A real button, so keyboard, screen readers and tests can use it too.
    const string GearXaml =
        "<Button xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml' " +
        "Width='30' Height='30' Cursor='Hand' ToolTip='Settings' AutomationProperties.Name='Settings' Focusable='False' " +
        "Margin='9,0' VerticalAlignment='Center' Opacity='0'>" +
        "<Button.Template><ControlTemplate TargetType='Button'>" +
        "<Border Background='Transparent'>" +
        "<TextBlock x:Name='Glyph' Text='&#xE713;' FontFamily='Segoe Fluent Icons, Segoe MDL2 Assets' FontSize='17' Foreground='#D9E6E6EA' " +
        "HorizontalAlignment='Center' VerticalAlignment='Center'/></Border>" +
        "<ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'>" +
        "<Setter TargetName='Glyph' Property='Foreground' Value='White'/></Trigger></ControlTemplate.Triggers>" +
        "</ControlTemplate></Button.Template></Button>";

    public void AddGear(bool iconLandsRight)
    {
        gear = (Button)XamlReader.Parse(GearXaml);
        gear.HorizontalAlignment = iconLandsRight ? HorizontalAlignment.Left : HorizontalAlignment.Right;
        gear.Click += (s, e) => GearClicked = true;
        ((Grid)Find<Border>("Card").Child).Children.Add(gear);
    }
    public void MoveToggle()
    {
        if (gear != null) { gear.Opacity = 1; gear.BeginAnimation(UIElement.OpacityProperty, Frames(0, 0, 520, 0, 860, 1)); }
        if (Find<Grid>("Knob").Visibility != Visibility.Visible) return;
        var knob = Find<Grid>("Knob");
        var ease = new CubicEase { EasingMode = EasingMode.EaseInOut };
        knob.RenderTransform.BeginAnimation(TranslateTransform.XProperty, To(target, 700, ease));

        var face = Find<Grid>("Face").RenderTransform;
        face.BeginAnimation(ScaleTransform.ScaleXProperty, Frames(0, 1, 150, 0.9, 380, 1.45, 640, 1, 740, 0.84, 860, 1.07, 960, 1));
        face.BeginAnimation(ScaleTransform.ScaleYProperty, Frames(0, 1, 150, 1.06, 380, 0.76, 640, 1, 740, 1.12, 860, 0.95, 960, 1));

        bool toRight = target > 0;
        ((ScaleTransform)Find<Canvas>("Tail").RenderTransform).ScaleX = toRight ? 1 : -1;
        var water = Find<Path>("Water");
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
            if (gear != null) gear.BeginAnimation(UIElement.OpacityProperty, To(0, 120));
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
