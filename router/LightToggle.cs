// EXPERIMENT - never release from this branch.
// The Light notification: the same capsule, drawn as a picture and shown in a plain Windows
// layered window. WPF is never loaded. The pictures are drawn once and saved; later switches
// load the saved pixels, so the drawing library is not loaded either. While the card moves,
// only its position and transparency change; nothing is redrawn.
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

static class LightToggle
{
    // preview: show the notification without switching anything (for measuring).
    [MethodImpl(MethodImplOptions.NoInlining)]
    public static int Run(bool preview)
    {
        var mutex = new Mutex(false, @"Local\AutomaticBrowserSwitcherRouterTest");
        try { if (!mutex.WaitOne(0)) return 0; }
        catch (AbandonedMutexException) { }
        try
        {
            Trace.Mark("start");
            string from = Browsers.Chosen();
            string problem = null;
            if (!preview)
            {
                if (!Browsers.RouterIsDefault()) problem = "The router is not your default browser";
                else if (from == null || !Browsers.Installed(Browsers.Other(from))) problem = "Brave and Chrome are not both installed";
            }
            if (problem != null)
            {
                var fail = new LightCard(problem, "Click to open Settings", null, true);
                var answer = fail.Run(10000);
                if (answer != LightCard.Result.Timeout)
                    Process.Start("ms-settings:defaultapps?registeredAppUser=" + Names.AppKey).Dispose();
                return 1;
            }

            string to = preview ? (from ?? "Brave") : Browsers.Other(from);
            if (!preview) { Browsers.Choose(to); Trace.Mark("switched"); }
            var card = new LightCard("Switched to " + Browsers.Short(to), "Links now open in " + Browsers.Short(to), Shortcuts.Icon(to), false);
            var result = card.Run(Settings.ShowMs);
            // A click anywhere on it opens Settings.
            if (result != LightCard.Result.Timeout) { Trace.Mark("gear"); OpenSettings(); }
            if (!preview) Shortcuts.Update(to);
            Trace.Mark("done");
            return 0;
        }
        finally { mutex.ReleaseMutex(); }
    }

    // In its own process, so this one can end and free its memory. Not while measuring.
    public static void OpenSettings()
    {
        if (!string.IsNullOrEmpty(Environment.GetEnvironmentVariable("ROUTER_TRACE"))) return;
        Process.Start(Names.Exe, "--settings").Dispose();
    }
}

// A rectangle in screen pixels, relative to the card's window.
struct Box
{
    public int X, Y, W, H;
    public Box(int x, int y, int w, int h) { X = x; Y = y; W = w; H = h; }
    public bool Contains(int x, int y) { return W > 0 && x >= X && x < X + W && y >= Y && y < Y + H; }
}

class LightCard
{
    public enum Result { Timeout, Clicked, Gear }

    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct SIZE { public int W, H; }
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct BLEND { public byte Op, Flags, Alpha, Format; }
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr Hwnd; public uint Message; public IntPtr W, L; public uint Time; public POINT Pt; }
    [StructLayout(LayoutKind.Sequential)]
    struct BITMAPINFOHEADER { public int Size, Width, Height; public short Planes, BitCount; public int Compression, SizeImage, XPels, YPels, ClrUsed, ClrImportant; }
    delegate IntPtr WndProc(IntPtr h, uint m, IntPtr w, IntPtr l);
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct WNDCLASSEX
    {
        public uint Size, Style; public WndProc Proc; public int ClsExtra, WndExtra;
        public IntPtr Instance, Icon, Cursor, Background; public string Menu, Name; public IntPtr IconSmall;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern ushort RegisterClassExW(ref WNDCLASSEX c);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr inst, IntPtr param);
    [DllImport("user32.dll")] static extern IntPtr DefWindowProcW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool PeekMessageW(out MSG m, IntPtr h, uint min, uint max, uint remove);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG m);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessageW(ref MSG m);
    [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr dst, ref POINT at, ref SIZE size, IntPtr src, ref POINT from, uint key, ref BLEND blend, uint flags);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern bool SystemParametersInfoW(uint action, uint param, ref RECT r, uint ini);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern IntPtr LoadCursorW(IntPtr inst, IntPtr id);
    [DllImport("user32.dll")] static extern IntPtr SetCursor(IntPtr c);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr obj);
    [DllImport("gdi32.dll")] static extern int GetDeviceCaps(IntPtr dc, int index);
    [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc, ref BITMAPINFOHEADER info, uint usage, out IntPtr bits, IntPtr section, uint offset);
    [DllImport("kernel32.dll")] static extern IntPtr GetModuleHandleW(IntPtr name);
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);
    [DllImport("winmm.dll")] static extern uint timeEndPeriod(uint ms);

    public const int CardW = 280, CardH = 48, Pad = 14;    // in 1/96 inch, like WPF
    // Change this when the drawing changes, so saved pictures are drawn again.
    const string Look = "light-3";
    readonly float scale;
    readonly int width, height;
    readonly IntPtr memDc, normal, hover;                   // the two pictures (gear plain / lit)
    readonly Box gear;
    readonly WndProc proc;                                  // kept alive while the window exists
    IntPtr window;
    POINT home;
    Result clicked = Result.Timeout;
    bool clickedSet;

    public LightCard(string title, string detail, string iconFile, bool fail)
    {
        SetProcessDPIAware();
        IntPtr screen = GetDC(IntPtr.Zero);
        scale = GetDeviceCaps(screen, 88) / 96f;
        memDc = CreateCompatibleDC(screen);
        ReleaseDC(IntPtr.Zero, screen);
        width = (int)Math.Ceiling((CardW + 2 * Pad) * scale);
        height = (int)Math.Ceiling((CardH + 2 * Pad) * scale);
        gear = fail ? new Box() : new Box((int)((Pad + CardW - 42) * scale), (int)((Pad - 4 + 7) * scale), (int)(34 * scale), (int)(34 * scale));
        normal = Picture(title, detail, iconFile, fail, false);
        hover = fail ? normal : Picture(title, detail, iconFile, fail, true);
        proc = Handle;
    }

    // The saved picture if there is one for exactly this text, icon, size and look; otherwise
    // it is drawn now and saved for next time.
    IntPtr Picture(string title, string detail, string iconFile, bool fail, bool gearLit)
    {
        string iconStamp = iconFile == null ? "" : iconFile + File.GetLastWriteTimeUtc(iconFile).Ticks;
        string key = string.Join("|", Look, width, height, scale, title, detail, iconStamp, fail, gearLit);
        string file = Path.Combine(Names.Data, "pictures", Fnv(key) + ".bgra");
        byte[] pixels = null;
        try { if (File.Exists(file)) { pixels = File.ReadAllBytes(file); Trace.Mark("picture-saved"); } } catch { }
        if (pixels == null || pixels.Length != width * height * 4)
        {
            pixels = LightPainter.Paint(width, height, scale, title, detail, iconFile, fail, gearLit);
            Trace.Mark("picture-drawn");
            try { Directory.CreateDirectory(Path.GetDirectoryName(file)); File.WriteAllBytes(file, pixels); } catch { }
        }
        var info = new BITMAPINFOHEADER { Size = 40, Width = width, Height = -height, Planes = 1, BitCount = 32 };
        IntPtr bits;
        IntPtr bitmap = CreateDIBSection(memDc, ref info, 0, out bits, IntPtr.Zero, 0);
        Marshal.Copy(pixels, 0, bits, pixels.Length);
        return bitmap;
    }

    static string Fnv(string text)
    {
        ulong hash = 14695981039346656037;
        foreach (byte b in Encoding.UTF8.GetBytes(text)) { hash ^= b; hash *= 1099511628211; }
        return hash.ToString("x16");
    }

    IntPtr Handle(IntPtr h, uint m, IntPtr w, IntPtr l)
    {
        const uint WM_MOUSEACTIVATE = 0x21, WM_SETCURSOR = 0x20, WM_LBUTTONUP = 0x202;
        if (m == WM_MOUSEACTIVATE) return (IntPtr)3;                     // MA_NOACTIVATE: never take focus
        if (m == WM_SETCURSOR)                                         // every card opens something when clicked
        {
            SetCursor(LoadCursorW(IntPtr.Zero, (IntPtr)32649));         // hand
            return (IntPtr)1;
        }
        if (m == WM_LBUTTONUP && !clickedSet)
        {
            long lp = (long)l;
            int x = (short)(lp & 0xFFFF), y = (short)((lp >> 16) & 0xFFFF);
            clicked = gear.Contains(x, y) ? Result.Gear : Result.Clicked;
            clickedSet = true;
        }
        return DefWindowProcW(h, m, w, l);
    }

    bool Over(Box area)
    {
        POINT p; GetCursorPos(out p);
        return area.Contains(p.X - home.X, p.Y - home.Y);
    }

    bool atRight;
    int slide;
    // How far from home: from the right at the top right, from above at the top centre.
    int Offset(double share) { return (int)(slide * share); }

    void Place(int offset, byte alpha, bool lit)
    {
        var at = atRight ? new POINT { X = home.X + offset, Y = home.Y } : new POINT { X = home.X, Y = home.Y - offset };
        var size = new SIZE { W = width, H = height };
        var from = new POINT();
        var blend = new BLEND { Op = 0, Flags = 0, Alpha = alpha, Format = 1 };
        SelectObject(memDc, lit ? hover : normal);
        UpdateLayeredWindow(window, IntPtr.Zero, ref at, ref size, memDc, ref from, 0, ref blend, 2);
    }

    static double EaseOut(double t) { t = 1 - t; return 1 - t * t * t; }

    // Shows the card for `ms` (paused while the pointer is over it) and returns how it ended.
    public Result Run(int ms)
    {
        var cls = new WNDCLASSEX();
        cls.Size = (uint)Marshal.SizeOf(typeof(WNDCLASSEX));
        cls.Proc = proc;
        cls.Instance = GetModuleHandleW(IntPtr.Zero);
        cls.Cursor = LoadCursorW(IntPtr.Zero, (IntPtr)32512);
        cls.Name = "SwitchBrowserLightCard";
        RegisterClassExW(ref cls);
        var area = new RECT();
        SystemParametersInfoW(0x30, 0, ref area, 0);                   // work area: above the taskbar
        // Top centre: as high as the app's own notification, 8 below the top of the screen area.
        // Top right: just below a maximised window's title bar, so its buttons are never covered.
        // The capsule is drawn (Pad - 4) below the window's top edge (room for the shadow).
        atRight = Settings.AtRight;
        int x = atRight ? area.R - width - (int)(4 * scale) : area.L + (area.R - area.L - width) / 2;
        int capsuleTop = atRight ? Placement.TitleBar() + (int)(6 * scale) : (int)(8 * scale);
        home = new POINT { X = x, Y = area.T + capsuleTop - (int)((Pad - 4) * scale) };
        window = CreateWindowExW(0x80000 | 0x8 | 0x80 | 0x8000000, cls.Name, "Switch Browser", 0x80000000,
            home.X, home.Y, width, height, IntPtr.Zero, IntPtr.Zero, cls.Instance, IntPtr.Zero);

        const int inMs = 200, outMs = 180;
        slide = (int)(28 * scale);
        var clock = Stopwatch.StartNew();
        var gaps = new FrameGaps();
        timeBeginPeriod(1);
        try
        {
            // In: slide from the right and fade up.
            bool first = true;
            while (clock.ElapsedMilliseconds < inMs)
            {
                double t = EaseOut(clock.ElapsedMilliseconds / (double)inMs);
                Place(Offset(1 - t), (byte)(255 * t), false);
                if (first) { ShowWindow(window, 8); Trace.Mark("visible"); first = false; }
                gaps.Frame();
                Pump(); Thread.Sleep(15);
            }
            Place(0, 255, false);
            gaps.Frame();
            timeEndPeriod(1);

            // Hold: counts down only while the pointer is not over the card.
            long shown = 0, last = clock.ElapsedMilliseconds;
            bool lit = false;
            var whole = new Box(0, 0, width, height);
            while (shown < ms - inMs - outMs && !clickedSet)
            {
                Pump();
                Thread.Sleep(30);
                long now = clock.ElapsedMilliseconds;
                if (!Over(whole)) shown += now - last;
                last = now;
                bool want = Over(whole);          // the whole card is clickable: the gear lights up
                if (want != lit) { lit = want; Place(0, 255, lit); }
            }

            // Out: fade and slide back.
            timeBeginPeriod(1);
            gaps.Pause();
            var outClock = Stopwatch.StartNew();
            while (outClock.ElapsedMilliseconds < outMs)
            {
                double t = outClock.ElapsedMilliseconds / (double)outMs;
                Place(Offset(t * t), (byte)(255 * (1 - t)), false);
                gaps.Frame();
                Pump(); Thread.Sleep(15);
            }
        }
        finally
        {
            timeEndPeriod(1);
            DestroyWindow(window);
            DeleteObject(normal);
            if (hover != normal) DeleteObject(hover);
            DeleteDC(memDc);
        }
        Trace.Mark(gaps.Report());
        return clickedSet ? clicked : Result.Timeout;
    }

    static void Pump()
    {
        MSG m;
        while (PeekMessageW(out m, IntPtr.Zero, 0, 0, 1)) { TranslateMessage(ref m); DispatchMessageW(ref m); }
    }
}

// Counts frames during the moving parts and keeps the longest gap between two of them.
class FrameGaps
{
    readonly Stopwatch clock = Stopwatch.StartNew();
    long last = -1;
    int count;
    double worst;
    public void Frame()
    {
        long now = clock.ElapsedTicks;
        if (last >= 0)
        {
            count++;
            double gap = (now - last) * 1000.0 / Stopwatch.Frequency;
            if (gap > worst) worst = gap;
        }
        last = now;
    }
    public void Pause() { last = -1; }
    public string Report()
    {
        return "frames " + count + " worst " + worst.ToString("0.0", System.Globalization.CultureInfo.InvariantCulture);
    }
}
