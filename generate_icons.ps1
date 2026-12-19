param(
    [string]$sourcePath = "C:\Users\Administrator\.gemini\antigravity\brain\dc2776a6-327b-4ca3-8ebd-0a1de13a9d0e\.user_uploaded\media_1793716887824_281f8fec.png",
    [string]$projectRoot = "d:\esjdev\esjdev"
)

Add-Type -AssemblyName System.Drawing

$genScript = @"
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

public class IconGenerator {
    private static float SmoothStep(float edge0, float edge1, float x) {
        float t = Math.Min(Math.Max((x - edge0) / (edge1 - edge0), 0.0f), 1.0f);
        return t * t * (3.0f - 2.0f * t);
    }

    public static Bitmap GenerateCrispEmblem(string srcPath, int size) {
        using (Bitmap src = new Bitmap(srcPath)) {
            int minX = src.Width, minY = src.Height, maxX = 0, maxY = 0;
            for (int y = 0; y < src.Height; y++) {
                for (int x = 0; x < src.Width; x++) {
                    Color c = src.GetPixel(x, y);
                    if (c.R < 245 || c.G < 245 || c.B < 245) {
                        if (x < minX) minX = x;
                        if (x > maxX) maxX = x;
                        if (y < minY) minY = y;
                        if (y > maxY) maxY = y;
                    }
                }
            }

            int cropW = maxX - minX + 1;
            int cropH = maxY - minY + 1;
            Bitmap alphaBmp = new Bitmap(cropW, cropH, PixelFormat.Format32bppArgb);
            for (int y = 0; y < cropH; y++) {
                for (int x = 0; x < cropW; x++) {
                    Color c = src.GetPixel(minX + x, minY + y);
                    float gb = (c.G + c.B) / 2f;
                    float a = 1.0f - (gb - 24f) / (255f - 24f);
                    if (a < 0f) a = 0f;
                    if (a > 1f) a = 1f;
                    int aByte = (int)Math.Round(a * 255f);
                    alphaBmp.SetPixel(x, y, Color.FromArgb(aByte, 255, 255, 255));
                }
            }

            float scale = Math.Min((float)(size * 0.90) / cropW, (float)(size * 0.90) / cropH);
            int drawW = (int)Math.Round(cropW * scale);
            int drawH = (int)Math.Round(cropH * scale);
            int drawX = (size - drawW) / 2;
            int drawY = (size - drawH) / 2;

            Bitmap bigAlpha = new Bitmap(size, size, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(bigAlpha)) {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.SmoothingMode = SmoothingMode.HighQuality;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.CompositingQuality = CompositingQuality.HighQuality;
                g.Clear(Color.FromArgb(0, 0, 0, 0));
                g.DrawImage(alphaBmp, drawX, drawY, drawW, drawH);
            }

            Bitmap emblem = new Bitmap(size, size, PixelFormat.Format32bppArgb);
            for (int y = 0; y < size; y++) {
                for (int x = 0; x < size; x++) {
                    Color c = bigAlpha.GetPixel(x, y);
                    float rawA = c.A / 255f;
                    float sharpA = SmoothStep(0.38f, 0.62f, rawA);
                    int aFinal = (int)Math.Round(sharpA * 255f);
                    if (aFinal > 0) {
                        emblem.SetPixel(x, y, Color.FromArgb(aFinal, 161, 25, 23));
                    } else {
                        emblem.SetPixel(x, y, Color.FromArgb(0, 0, 0, 0));
                    }
                }
            }

            alphaBmp.Dispose();
            bigAlpha.Dispose();
            return emblem;
        }
    }

    public static Bitmap GenerateAdaptiveForeground(Bitmap masterEmblem, int size) {
        Bitmap fg = new Bitmap(size, size, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(fg)) {
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.SmoothingMode = SmoothingMode.HighQuality;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.CompositingQuality = CompositingQuality.HighQuality;
            g.Clear(Color.Transparent);

            // In Android adaptive icon (108dp canvas), the safe zone is inner 66dp or ~60% size
            float emblemSize = size * 0.58f;
            float offset = (size - emblemSize) / 2f;
            g.DrawImage(masterEmblem, offset, offset, emblemSize, emblemSize);
        }
        return fg;
    }

    public static Bitmap GenerateLegacySquircleIcon(Bitmap masterEmblem, int size) {
        Bitmap icon = new Bitmap(size, size, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(icon)) {
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.SmoothingMode = SmoothingMode.HighQuality;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.CompositingQuality = CompositingQuality.HighQuality;
            g.Clear(Color.Transparent);

            // Draw rounded white background
            float pad = size * 0.05f;
            float cornerRadius = size * 0.22f;
            RectangleF rect = new RectangleF(pad, pad, size - pad * 2f, size - pad * 2f);

            using (GraphicsPath path = GetRoundedRect(rect, cornerRadius)) {
                // Subtle shadow
                using (SolidBrush shadowBrush = new SolidBrush(Color.FromArgb(35, 0, 0, 0))) {
                    RectangleF shadowRect = new RectangleF(pad, pad + size * 0.02f, size - pad * 2f, size - pad * 2f);
                    using (GraphicsPath shadowPath = GetRoundedRect(shadowRect, cornerRadius)) {
                        g.FillPath(shadowBrush, shadowPath);
                    }
                }

                // White card background
                using (SolidBrush bgBrush = new SolidBrush(Color.White)) {
                    g.FillPath(bgBrush, path);
                }

                // Subtle border
                using (Pen borderPen = new Pen(Color.FromArgb(25, 0, 0, 0), Math.Max(1f, size * 0.015f))) {
                    g.DrawPath(borderPen, path);
                }
            }

            // Draw emblem in center (64% size)
            float emblemSize = size * 0.64f;
            float offset = (size - emblemSize) / 2f;
            g.DrawImage(masterEmblem, offset, offset, emblemSize, emblemSize);
        }
        return icon;
    }

    public static Bitmap GenerateLegacyRoundIcon(Bitmap masterEmblem, int size) {
        Bitmap icon = new Bitmap(size, size, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(icon)) {
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.SmoothingMode = SmoothingMode.HighQuality;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.CompositingQuality = CompositingQuality.HighQuality;
            g.Clear(Color.Transparent);

            float pad = size * 0.05f;
            RectangleF rect = new RectangleF(pad, pad, size - pad * 2f, size - pad * 2f);

            // Subtle shadow
            using (SolidBrush shadowBrush = new SolidBrush(Color.FromArgb(35, 0, 0, 0))) {
                RectangleF shadowRect = new RectangleF(pad, pad + size * 0.02f, size - pad * 2f, size - pad * 2f);
                g.FillEllipse(shadowBrush, shadowRect);
            }

            // White circular background
            using (SolidBrush bgBrush = new SolidBrush(Color.White)) {
                g.FillEllipse(bgBrush, rect);
            }

            // Subtle border
            using (Pen borderPen = new Pen(Color.FromArgb(25, 0, 0, 0), Math.Max(1f, size * 0.015f))) {
                g.DrawEllipse(borderPen, rect);
            }

            // Draw emblem in center (60% size)
            float emblemSize = size * 0.60f;
            float offset = (size - emblemSize) / 2f;
            g.DrawImage(masterEmblem, offset, offset, emblemSize, emblemSize);
        }
        return icon;
    }

    private static GraphicsPath GetRoundedRect(RectangleF bounds, float radius) {
        GraphicsPath path = new GraphicsPath();
        float diameter = radius * 2f;
        SizeF size = new SizeF(diameter, diameter);
        RectangleF arc = new RectangleF(bounds.Location, size);

        path.AddArc(arc, 180, 90);
        arc.X = bounds.Right - diameter;
        path.AddArc(arc, 270, 90);
        arc.Y = bounds.Bottom - diameter;
        path.AddArc(arc, 0, 90);
        arc.X = bounds.Left;
        path.AddArc(arc, 90, 90);

        path.CloseFigure();
        return path;
    }
}
"@

Add-Type -TypeDefinition $genScript -ReferencedAssemblies System.Drawing

New-Item -ItemType Directory -Force -Path "$projectRoot\assets\images" | Out-Null
New-Item -ItemType Directory -Force -Path "$projectRoot\android\app\src\main\res\mipmap-anydpi-v26" | Out-Null

$master = [IconGenerator]::GenerateCrispEmblem($sourcePath, 1024)

# 1. In-app Logo (512x512 transparent emblem)
$logo512 = [IconGenerator]::GenerateCrispEmblem($sourcePath, 512)
$logo512.Save("$projectRoot\assets\images\logo.png", [System.Drawing.Imaging.ImageFormat]::Png)
$logo512.Dispose()

# 2. App Icon (512x512)
$appIcon512 = [IconGenerator]::GenerateLegacySquircleIcon($master, 512)
$appIcon512.Save("$projectRoot\assets\images\app_icon.png", [System.Drawing.Imaging.ImageFormat]::Png)
$appIcon512.Save("$projectRoot\android\app\src\main\ic_launcher-playstore.png", [System.Drawing.Imaging.ImageFormat]::Png)
$appIcon512.Dispose()

# 3. Android densities
$densities = @(
    @{ folder="mipmap-mdpi"; launcher=48; fg=108 },
    @{ folder="mipmap-hdpi"; launcher=72; fg=162 },
    @{ folder="mipmap-xhdpi"; launcher=96; fg=216 },
    @{ folder="mipmap-xxhdpi"; launcher=144; fg=324 },
    @{ folder="mipmap-xxxhdpi"; launcher=192; fg=432 }
)

foreach ($d in $densities) {
    $dir = "$projectRoot\android\app\src\main\res\$($d.folder)"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    
    # ic_launcher.png
    $launcher = [IconGenerator]::GenerateLegacySquircleIcon($master, $d.launcher)
    $launcher.Save("$dir\ic_launcher.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $launcher.Dispose()

    # ic_launcher_round.png
    $round = [IconGenerator]::GenerateLegacyRoundIcon($master, $d.launcher)
    $round.Save("$dir\ic_launcher_round.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $round.Dispose()

    # ic_launcher_foreground.png
    $fg = [IconGenerator]::GenerateAdaptiveForeground($master, $d.fg)
    $fg.Save("$dir\ic_launcher_foreground.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $fg.Dispose()
}

$master.Dispose()
Write-Output "SUCCESS: Generated all logos and mipmap icons!"

