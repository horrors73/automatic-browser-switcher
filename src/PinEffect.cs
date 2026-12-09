// A short effect on the taskbar pin when it changes browser. Windows does not animate pinned
// icons, so a small see-through window is drawn over the pin for about half a second: it covers
// the old icon with the taskbar's own colour, plays the effect, and fades once Windows has
// redrawn the real pin underneath. Plain Win32 drawing, like the Light notification.
using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Automation;

static class PinEffect
{
    public static readonly string[] Effects = { "drop", "wobble", "pop" };

    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct SIZE { public int W, H; }
    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct BLEND { public byte Op, Flags, Alpha, Format; }
    [StructLayout(LayoutKind.Sequential)]
    struct BITMAPINFOHEADER { public int Size, Width, Height; public short Planes, BitCount; public int Compression, SizeImage, XPels, YPels, ClrUsed, ClrImportant; }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr inst, IntPtr param);
    [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowW(string cls, string name);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr dst, ref POINT at, ref SIZE size, IntPtr src, ref POINT from, uint key, ref BLEND blend, uint flags);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("gdi32.dll")] static extern uint GetPixel(IntPtr dc, int x, int y);
    [DllImport("gdi32.dll")] static extern int GetDeviceCaps(IntPtr dc, int index);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr obj);
    [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc, ref BITMAPINFOHEADER info, uint usage, out IntPtr bits, IntPtr section, uint offset);
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);
    [DllImport("winmm.dll")] static extern uint timeEndPeriod(uint ms);

    // Where the Switch Browser pin is on the taskbar, in screen pixels; empty if not found
    // (not pinned, taskbar hidden). Windows' accessibility interface, as screen readers use.
    public static Rectangle FindPin()
    {
        try
        {
            SetProcessDPIAware();
            // The taskbar window directly (searching all windows for it can fail while another
            // window is not answering), else that search.
            IntPtr trayWindow = FindWindowW("Shell_TrayWnd", null);
            var tray = trayWindow != IntPtr.Zero ? AutomationElement.FromHandle(trayWindow)
                : AutomationElement.RootElement.FindFirst(TreeScope.Children, new PropertyCondition(AutomationElement.ClassNameProperty, "Shell_TrayWnd"));
            if (tray == null) return Rectangle.Empty;
            var buttons = tray.FindAll(TreeScope.Descendants,
                new PropertyCondition(AutomationElement.ClassNameProperty, "Taskbar.TaskListButtonAutomationPeer"));
            foreach (AutomationElement button in buttons)
            {
                string name = button.Current.Name ?? "";
                if (!name.StartsWith(Names.Title) || name.StartsWith(Names.Title + " Settings")) continue;
                var r = button.Current.BoundingRectangle;
                if (r.IsEmpty || r.Width < 8) continue;
                return new Rectangle((int)r.X, (int)r.Y, (int)r.Width, (int)r.Height);
            }
        }
        catch (Exception) { }
        return Rectangle.Empty;
    }

    // Where the pin was last time, saved with a picture of the pin's icon there. Trusted only
    // while that icon is still on the screen at that spot (a 24 x 24 copy of the screen,
    // about a millisecond); otherwise the pin is looked up again.
    static string LookFile(string iconFile) { return Path.Combine(Names.Data, "pin-" + Path.GetFileNameWithoutExtension(iconFile) + ".look"); }

    static int IconSide(Rectangle pin, out Rectangle square)
    {
        IntPtr screen = GetDC(IntPtr.Zero);
        float scale = GetDeviceCaps(screen, 88) / 96f;
        ReleaseDC(IntPtr.Zero, screen);
        int icon = (int)Math.Round(24 * scale);
        square = new Rectangle(pin.X + pin.Width / 2 - icon / 2, pin.Y + pin.Height / 2 - icon / 2, icon, icon);
        return icon;
    }

    static byte[] Copy(Rectangle square)
    {
        using (var b = new Bitmap(square.Width, square.Height, PixelFormat.Format32bppArgb))
        {
            using (var g = Graphics.FromImage(b)) g.CopyFromScreen(square.X, square.Y, 0, 0, b.Size);
            var data = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var pixels = new byte[b.Width * b.Height * 4];
            for (int y = 0; y < b.Height; y++) Marshal.Copy(data.Scan0 + y * data.Stride, pixels, y * b.Width * 4, b.Width * 4);
            b.UnlockBits(data);
            return pixels;
        }
    }

    // Keeps the spot, with the picture Play took there, only if the real pin was found there.
    public static void Remember(Rectangle pin, string shownIcon)
    {
        try
        {
            if (!LandedOnPin || LastLook == null) { try { File.Delete(LookFile(shownIcon)); } catch (Exception) { } return; }
            Rectangle square;
            IconSide(pin, out square);
            byte[] pixels = LastLook;
            Directory.CreateDirectory(Names.Data);
            using (var file = new BinaryWriter(File.Create(LookFile(shownIcon))))
            {
                file.Write(File.GetLastWriteTimeUtc(shownIcon).Ticks);
                file.Write(pin.X); file.Write(pin.Y); file.Write(pin.Width); file.Write(pin.Height);
                file.Write(square.Width);
                file.Write(pixels);
            }
        }
        catch (Exception) { }
    }

    public static Rectangle RememberedPin(string iconFile)
    {
        try
        {
            SetProcessDPIAware();
            string look = LookFile(iconFile);
            if (!File.Exists(look)) return Rectangle.Empty;
            using (var file = new BinaryReader(File.OpenRead(look)))
            {
                if (file.ReadInt64() != File.GetLastWriteTimeUtc(iconFile).Ticks) return Rectangle.Empty;   // icon redrawn
                var pin = new Rectangle(file.ReadInt32(), file.ReadInt32(), file.ReadInt32(), file.ReadInt32());
                int side = file.ReadInt32();
                Rectangle square;
                if (IconSide(pin, out square) != side) return Rectangle.Empty;                       // scale changed
                byte[] saved = file.ReadBytes(side * side * 4);
                if (saved.Length != side * side * 4) return Rectangle.Empty;
                byte[] now = Copy(square);
                // The same picture, allowing for the hover highlight behind the icon: few pixels
                // may differ by much.
                int differ = 0;
                for (int i = 0; i < now.Length; i += 4)
                    if (Math.Abs(now[i] - saved[i]) + Math.Abs(now[i + 1] - saved[i + 1]) + Math.Abs(now[i + 2] - saved[i + 2]) > 90) differ++;
                return differ <= side * side / 8 ? pin : Rectangle.Empty;
            }
        }
        catch (Exception) { return Rectangle.Empty; }
    }

    // The icon file's picture of exactly `size` pixels if it has one, otherwise the nearest larger.
    static Bitmap ExactPicture(string file, int size)
    {
        byte[] data = File.ReadAllBytes(file);
        int count = BitConverter.ToUInt16(data, 4), best = -1, bestSize = int.MaxValue;
        for (int i = 0; i < count; i++)
        {
            int s = data[6 + 16 * i] == 0 ? 256 : data[6 + 16 * i];
            if (s >= size && s < bestSize) { best = i; bestSize = s; }
        }
        if (best < 0) return IconPicture(file, size);
        int entry = 6 + 16 * best;
        using (var stream = new MemoryStream(data, BitConverter.ToInt32(data, entry + 12), BitConverter.ToInt32(data, entry + 8)))
        using (var image = Image.FromStream(stream))
            return new Bitmap(image);
    }

    // The icon's picture at about `size` pixels (icons are PNG pictures, one for each size).
    static Bitmap IconPicture(string file, int size)
    {
        byte[] data = File.ReadAllBytes(file);
        int count = BitConverter.ToUInt16(data, 4), best = -1, bestSize = 0;
        for (int i = 0; i < count; i++)
        {
            int s = data[6 + 16 * i] == 0 ? 256 : data[6 + 16 * i];
            // The smallest picture at least twice the size, so turning and growing stay sharp.
            if (best < 0 || (s >= size * 2 && (bestSize < size * 2 || s < bestSize)) || (bestSize < size * 2 && s > bestSize)) { best = i; bestSize = s; }
        }
        int entry = 6 + 16 * best;
        int length = BitConverter.ToInt32(data, entry + 8), offset = BitConverter.ToInt32(data, entry + 12);
        using (var stream = new MemoryStream(data, offset, length))
        using (var image = Image.FromStream(stream))
            return new Bitmap(image);
    }

    static Color Sample(IntPtr screen, int x, int y)
    {
        uint c = GetPixel(screen, x, y);
        return Color.FromArgb((int)(c & 0xFF), (int)((c >> 8) & 0xFF), (int)((c >> 16) & 0xFF));
    }

    // Plays `effect` over the pin, from the old icon to the new one. `changePin` is started at
    // once: it gives the real pin its new icon (Windows takes about 0.3 s to redraw it).
    public static void Play(string effect, Rectangle pin, string fromIcon, string toIcon, Action changePin)
    {
        SetProcessDPIAware();
        IntPtr screen = GetDC(IntPtr.Zero);
        float scale = GetDeviceCaps(screen, 88) / 96f;
        int icon = (int)Math.Round(24 * scale);
        int cx = pin.X + pin.Width / 2, cy = pin.Y + pin.Height / 2;
        // A cover for the old icon, made from the taskbar beside it: each row blends from the
        // colour just left of the icon to the colour just right of it, so it follows the
        // taskbar's shading and the hover highlight.
        int patchSide = icon + (int)(6 * scale);
        var patch = new Bitmap(patchSide, patchSide, PixelFormat.Format32bppPArgb);
        using (var strip = new Bitmap(patchSide + 4, patchSide, PixelFormat.Format32bppArgb))
        {
            using (var g = Graphics.FromImage(strip))
                g.CopyFromScreen(cx - patchSide / 2 - 2, cy - patchSide / 2, 0, 0, strip.Size);
            for (int y = 0; y < patchSide; y++)
            {
                Color l = strip.GetPixel(0, y), r = strip.GetPixel(patchSide + 3, y);
                for (int x = 0; x < patchSide; x++)
                {
                    double k = (x + 0.5) / patchSide;
                    patch.SetPixel(x, y, Color.FromArgb((int)(l.R + (r.R - l.R) * k), (int)(l.G + (r.G - l.G) * k), (int)(l.B + (r.B - l.B) * k)));
                }
            }
        }
        IntPtr memDc = CreateCompatibleDC(screen);
        ReleaseDC(IntPtr.Zero, screen);

        // Room above the pin for the drop and the wobble's swing.
        int lift = (int)(icon * 1.8), width = pin.Width, height = pin.Height + lift;
        var info = new BITMAPINFOHEADER { Size = 40, Width = width, Height = -height, Planes = 1, BitCount = 32 };
        IntPtr bits;
        IntPtr dib = CreateDIBSection(memDc, ref info, 0, out bits, IntPtr.Zero, 0);
        SelectObject(memDc, dib);
        var at = new POINT { X = pin.X, Y = pin.Y - lift };
        var size = new SIZE { W = width, H = height };
        var origin = new POINT();
        IntPtr window = CreateWindowExW(0x80000 | 0x20 | 0x80 | 0x8 | 0x8000000, "Static", "", 0x80000000,
            at.X, at.Y, width, height, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);

        var canvas = new Bitmap(width, height, PixelFormat.Format32bppPArgb);
        var oldPicture = IconPicture(fromIcon, icon);
        var newPicture = IconPicture(toIcon, icon);
        float homeX = width / 2f, homeY = lift + pin.Height / 2f;

        // One picture of the effect: covers the old icon, then draws each icon with its own
        // offset, size, turn and opacity.
        Action<double, Action<Graphics>> frame = (fade, draw) =>
        {
            using (var g = Graphics.FromImage(canvas))
            {
                g.Clear(Color.Transparent);
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.DrawImageUnscaled(patch, (int)(homeX - patchSide / 2f), (int)(homeY - patchSide / 2f));
                draw(g);
            }
            var data = canvas.LockBits(new Rectangle(0, 0, width, height), ImageLockMode.ReadOnly, PixelFormat.Format32bppPArgb);
            var row = new byte[width * 4];
            for (int y = 0; y < height; y++)
            {
                Marshal.Copy(data.Scan0 + y * data.Stride, row, 0, row.Length);
                Marshal.Copy(row, 0, bits + y * width * 4, row.Length);
            }
            canvas.UnlockBits(data);
            var blend = new BLEND { Op = 0, Flags = 0, Alpha = (byte)(255 * fade), Format = 1 };
            UpdateLayeredWindow(window, IntPtr.Zero, ref at, ref size, memDc, ref origin, 0, ref blend, 2);
        };
        Action<Graphics, Bitmap, double, double, double, double> put = (g, picture, dy, grow, turn, opacity) =>
        {
            if (opacity <= 0.01 || grow <= 0.01) return;
            var state = g.Save();
            g.TranslateTransform(homeX, (float)(homeY + dy));
            g.RotateTransform((float)turn);
            float side = (float)(icon * grow);
            using (var look = new ImageAttributes())
            {
                look.SetColorMatrix(new ColorMatrix { Matrix33 = (float)Math.Min(1, opacity) });
                g.DrawImage(picture, new Rectangle((int)Math.Round(-side / 2), (int)Math.Round(-side / 2), (int)Math.Round(side), (int)Math.Round(side)),
                    0, 0, picture.Width, picture.Height, GraphicsUnit.Pixel, look);
            }
            g.Restore(state);
        };

        int duration = effect == "wobble" ? 560 : effect == "pop" ? 400 : 480;
        var clock = Stopwatch.StartNew();
        timeBeginPeriod(1);
        try
        {
            frame(1, g => put(g, oldPicture, 0, 1, 0, 1));
            ShowWindow(window, 8);
            Trace.Mark("effect-shown");
            // The real pin changes underneath while the effect plays.
            var change = new Thread(() => { try { changePin(); } catch (Exception) { } });
            change.SetApartmentState(ApartmentState.STA);
            change.Start();
            long changed = -1;
            while (true)
            {
                double ms = clock.ElapsedMilliseconds;
                if (changed < 0 && !change.IsAlive) { changed = (long)ms; Trace.Mark("pin-set"); }
                double t = Math.Min(1, ms / duration);
                frame(1, g => Draw(effect, t, icon, g, oldPicture, newPicture, put));
                // Ends once the effect is over and Windows has had time to redraw the real pin.
                if (t >= 1 && changed >= 0 && ms >= changed + 150) break;
                if (ms > 3000) break;
                Thread.Sleep(24);
            }
            Trace.Mark("effect-landed");
            // Hide the cover (the real pin underneath now looks the same) and check the real pin
            // is really there with the new icon. If the taskbar shifted meanwhile (a window
            // opened or closed), it is not: the effect is gone at once, and the spot is not kept.
            frame(0, g => { });
            Thread.Sleep(40);
            Rectangle square;
            IconSide(pin, out square);
            LastLook = Copy(square);
            LandedOnPin = Matches(LastLook, toIcon, square.Width);
            Trace.Mark(LandedOnPin ? "pin-checked" : "pin-moved");
        }
        finally
        {
            timeEndPeriod(1);
            DestroyWindow(window);
            Trace.Mark("effect-gone");
            DeleteObject(dib);
            DeleteDC(memDc);
            canvas.Dispose(); oldPicture.Dispose(); newPicture.Dispose(); patch.Dispose();
        }
    }

    // Set by Play: whether the real pin showed the new icon at the spot afterwards, and that spot's picture.
    public static bool LandedOnPin;
    static byte[] LastLook;

    // Whether a copy of the screen shows this icon: compared on the icon's solid pixels only.
    // The taskbar shows the icon file's own picture of that size, so that one is compared.
    static bool Matches(byte[] screen, string iconFile, int side)
    {
        using (var exact = ExactPicture(iconFile, side))
        using (var icon = new Bitmap(side, side, PixelFormat.Format32bppArgb))
        {
            using (var g = Graphics.FromImage(icon))
            {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.DrawImage(exact, 0, 0, side, side);
            }
            int solid = 0, alike = 0;
            for (int y = 0; y < side; y++)
                for (int x = 0; x < side; x++)
                {
                    Color c = icon.GetPixel(x, y);
                    if (c.A < 250) continue;
                    int i = (y * side + x) * 4;
                    solid++;
                    if (Math.Abs(screen[i + 2] - c.R) + Math.Abs(screen[i + 1] - c.G) + Math.Abs(screen[i] - c.B) <= 90) alike++;
                }
            return solid > 0 && alike >= solid * 3 / 4;
        }
    }

    // The effects, at time t from 0 to 1.
    static void Draw(string effect, double t, int icon, Graphics g, Bitmap oldPicture, Bitmap newPicture,
        Action<Graphics, Bitmap, double, double, double, double> put)
    {
        if (effect == "wobble")
        {
            // Tilts left and right, dying away; the icon changes at the first swing back.
            double turn = 16 * Math.Sin(t * Math.PI * 4) * (1 - t);
            double grow = 1 + 0.12 * Math.Sin(Math.PI * Math.Min(1, t * 1.6));
            double mix = Clamp((t - 0.22) / 0.16);
            put(g, oldPicture, 0, grow, turn, 1 - mix);
            put(g, newPicture, 0, grow, turn, mix);
        }
        else if (effect == "pop")
        {
            // The old icon shrinks away; the new one springs up, a little too big, then settles.
            double a = Clamp(t / 0.38), b = Clamp((t - 0.3) / 0.7);
            put(g, oldPicture, 0, 1 - 0.6 * a * a, 0, 1 - a);
            put(g, newPicture, 0, 0.4 + 0.6 * BackOut(b), 0, Clamp(b * 3));
        }
        else
        {
            // drop: the old icon sinks and fades; the new one falls in from above and bounces.
            double a = Clamp(t / 0.3), b = Clamp((t - 0.12) / 0.88);
            put(g, oldPicture, icon * 0.5 * a * a, 1 - 0.3 * a, 0, 1 - a);
            double fall = icon * 1.7 * (1 - BounceOut(b));
            put(g, newPicture, -fall, 1, 0, Clamp(b * 4));
        }
    }

    static double Clamp(double v) { return v < 0 ? 0 : v > 1 ? 1 : v; }

    static double BackOut(double t) { const double s = 2.2; t -= 1; return t * t * ((s + 1) * t + s) + 1; }

    static double BounceOut(double t)
    {
        if (t < 1 / 2.75) return 7.5625 * t * t;
        if (t < 2 / 2.75) { t -= 1.5 / 2.75; return 7.5625 * t * t + 0.75; }
        if (t < 2.5 / 2.75) { t -= 2.25 / 2.75; return 7.5625 * t * t + 0.9375; }
        t -= 2.625 / 2.75; return 7.5625 * t * t + 0.984375;
    }

    static GraphicsPath Rounded(float x, float y, float w, float h, float r)
    {
        var path = new GraphicsPath();
        float d = r * 2;
        path.AddArc(x, y, d, d, 180, 90);
        path.AddArc(x + w - d, y, d, d, 270, 90);
        path.AddArc(x + w - d, y + h - d, d, d, 0, 90);
        path.AddArc(x, y + h - d, d, d, 90, 90);
        path.CloseFigure();
        return path;
    }

    // --preview-pin [drop|wobble|pop]: plays the effect (the chosen one if none is named) as the
    // pin changes to the other browser's icon, then back to this one. Nothing is switched.
    public static int Preview(string effect)
    {
        if (effect == null) effect = Settings.PinEffect;
        if (effect == "none") return 0;
        string from = Browsers.Chosen() ?? "Brave", to = Browsers.Other(from);
        string fromIcon = Shortcuts.Icon(from), toIcon = Shortcuts.Icon(to);
        Rectangle pin = FindPin();
        if (pin.IsEmpty || fromIcon == null || toIcon == null) return 1;
        Play(effect, pin, fromIcon, toIcon, () => Shortcuts.SetIcon(Shortcuts.Links(true), toIcon));
        Thread.Sleep(1500);
        Play(effect, pin, toIcon, fromIcon, () => Shortcuts.SetIcon(Shortcuts.Links(true), fromIcon));
        return 0;
    }
}
