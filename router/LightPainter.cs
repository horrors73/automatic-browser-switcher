// EXPERIMENT - never release from this branch.
// Draws the Light capsule. Kept apart from LightCard, so that the drawing library
// (System.Drawing) is loaded only when a picture has to be drawn, not on every switch.
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

static class LightPainter
{
    const int CardW = LightCard.CardW, CardH = LightCard.CardH, Pad = LightCard.Pad;

    // Returns the picture as premultiplied BGRA pixels, top row first (what Windows needs).
    [MethodImpl(MethodImplOptions.NoInlining)]
    public static byte[] Paint(int width, int height, float scale, string title, string detail, string iconFile, bool fail, bool gearLit)
    {
        using (var bitmap = new Bitmap(width, height, PixelFormat.Format32bppPArgb))
        {
            using (var g = Graphics.FromImage(bitmap))
            {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                g.ScaleTransform(scale, scale);
                var card = new RectangleF(Pad, Pad - 4, CardW, CardH);

                // Soft shadow, a few widening rings.
                for (int i = 6; i >= 1; i--)
                {
                    var ring = new RectangleF(card.X - i, card.Y + 3 - i + 2, card.Width + 2 * i, card.Height + 2 * i);
                    using (var path = Rounded(ring, CardH / 2f + i))
                    using (var brush = new SolidBrush(Color.FromArgb(9, 0, 0, 0))) g.FillPath(brush, path);
                }
                using (var body = Rounded(card, CardH / 2f))
                {
                    using (var glass = new LinearGradientBrush(card, Color.Black, Color.Black, LinearGradientMode.Vertical))
                    {
                        var blend = new ColorBlend();
                        blend.Colors = new[] { Hex(0xE6485670), Hex(0xE01A2132), Hex(0xE6233252) };
                        blend.Positions = new[] { 0f, 0.5f, 1f };
                        glass.InterpolationColors = blend;
                        g.FillPath(glass, body);
                    }
                    var gloss = new RectangleF(card.X + 13, card.Y + 1, CardW - 26, 19);
                    using (var shine = Rounded(gloss, 9.5f))
                    using (var brush = new LinearGradientBrush(gloss, Hex(0x48FFFFFF), Hex(0x00FFFFFF), LinearGradientMode.Vertical))
                        g.FillPath(brush, shine);
                    if (fail)
                        using (var pen = new Pen(Hex(0xE0EA4335), 1.2f)) g.DrawPath(pen, body);
                    else
                        using (var rim = new LinearGradientBrush(card, Color.Black, Color.Black, LinearGradientMode.Horizontal))
                        {
                            var blend = new ColorBlend();
                            blend.Colors = new[] { Hex(0xFFEA4335), Hex(0xFFFBBC05), Hex(0xFF34A853), Hex(0xFF4285F4) };
                            blend.Positions = new[] { 0f, 0.33f, 0.66f, 1f };
                            rim.InterpolationColors = blend;
                            using (var pen = new Pen(rim, 1.2f)) g.DrawPath(pen, body);
                        }
                }

                float textLeft = card.X + 16, textRight = card.Right - 16;
                if (iconFile != null)
                {
                    using (var picture = IconPicture(iconFile, 64))
                        if (picture != null) g.DrawImage(picture, card.X + 6, card.Y + 6, 36, 36);
                    textLeft = card.X + 48;
                }
                if (!fail)
                {
                    textRight = card.Right - 46;
                    // A soft round button, so the gear reads as something to click; brighter under the pointer.
                    var spot = new RectangleF(card.Right - 42, card.Y + 7, 34, 34);
                    using (var face = new SolidBrush(Hex(gearLit ? 0x5CFFFFFFu : 0x2EFFFFFFu))) g.FillEllipse(face, spot);
                    string glyphFont = HasFont("Segoe Fluent Icons") ? "Segoe Fluent Icons" : "Segoe MDL2 Assets";
                    using (var font = new Font(glyphFont, 18f, GraphicsUnit.Pixel))
                    using (var brush = new SolidBrush(Hex(0xFFFFFFFF)))
                    using (var centre = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                        g.DrawString("\uE713", font, brush, spot, centre);
                }
                var words = new RectangleF(textLeft, card.Y + 6, textRight - textLeft, CardH - 12);
                using (var head = new Font("Segoe UI Semibold", 12.5f, GraphicsUnit.Pixel))
                using (var small = new Font("Segoe UI", 11f, GraphicsUnit.Pixel))
                using (var white = new SolidBrush(Hex(0xFFF4F4F6)))
                using (var grey = new SolidBrush(Hex(0xFFCDD3E0)))
                using (var top = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Near, Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap })
                using (var bottom = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Far, Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap })
                {
                    g.DrawString(title, head, white, words, top);
                    g.DrawString(detail, small, grey, words, bottom);
                }
            }
            var data = bitmap.LockBits(new Rectangle(0, 0, width, height), ImageLockMode.ReadOnly, PixelFormat.Format32bppPArgb);
            try
            {
                var pixels = new byte[width * height * 4];
                for (int row = 0; row < height; row++)
                    Marshal.Copy(data.Scan0 + row * data.Stride, pixels, row * width * 4, width * 4);
                return pixels;
            }
            finally { bitmap.UnlockBits(data); }
        }
    }

    static GraphicsPath Rounded(RectangleF r, float radius)
    {
        var path = new GraphicsPath();
        float d = radius * 2;
        path.AddArc(r.X, r.Y, d, d, 180, 90);
        path.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        path.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        path.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        path.CloseFigure();
        return path;
    }

    static Color Hex(uint argb) { return Color.FromArgb(unchecked((int)argb)); }

    static bool HasFont(string name)
    {
        try { using (new FontFamily(name)) return true; }
        catch (ArgumentException) { return false; }
    }

    // One picture out of an .ico file: the given size, else the largest. Pictures stored as
    // PNG are read as PNG (System.Drawing.Icon misreads those).
    static Bitmap IconPicture(string file, int size)
    {
        byte[] data = System.IO.File.ReadAllBytes(file);
        int count = BitConverter.ToUInt16(data, 4), best = -1, bestSize = 0;
        for (int i = 0; i < count; i++)
        {
            int entry = 6 + 16 * i, w = data[entry] == 0 ? 256 : data[entry];
            if (w == size) { best = i; break; }
            if (w > bestSize) { bestSize = w; best = i; }
        }
        if (best < 0) return null;
        int at = 6 + 16 * best;
        int length = BitConverter.ToInt32(data, at + 8), offset = BitConverter.ToInt32(data, at + 12);
        if (data[offset] == 0x89 && data[offset + 1] == 0x50)
            using (var png = new System.IO.MemoryStream(data, offset, length))
            using (var image = Image.FromStream(png)) return new Bitmap(image);
        // A classic picture: wrap that one entry as a single-picture .ico.
        var one = new byte[6 + 16 + length];
        Array.Copy(data, 0, one, 0, 4);
        one[4] = 1;
        Array.Copy(data, at, one, 6, 12);
        BitConverter.GetBytes(22).CopyTo(one, 18);
        Array.Copy(data, offset, one, 22, length);
        using (var stream = new System.IO.MemoryStream(one))
        using (var icon = new Icon(stream)) return icon.ToBitmap();
    }
}
