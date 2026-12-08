$ErrorActionPreference = 'Stop'

$cs = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

public class SpriteGen
{
    public class Result
    {
        public string[] Base64;
        public int[] Sizes;
        public string Preview;
        public string BBox;
    }

    static byte[] LoadArgb(string path, out int W, out int H)
    {
        using (var src = new Bitmap(path))
        using (var bmp = new Bitmap(src.Width, src.Height, PixelFormat.Format32bppArgb))
        {
            using (var g = Graphics.FromImage(bmp))
            {
                g.CompositingMode = CompositingMode.SourceCopy;
                g.DrawImage(src, new Rectangle(0, 0, src.Width, src.Height));
            }
            W = bmp.Width; H = bmp.Height;
            var data = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var buf = new byte[data.Stride * H];
            Marshal.Copy(data.Scan0, buf, 0, buf.Length);
            bmp.UnlockBits(data);
            return buf;
        }
    }

    // background = white paper, plus the grey watermark glyphs sitting on it
    static bool IsBg(byte[] buf, int i)
    {
        int b = buf[i], g = buf[i + 1], r = buf[i + 2];
        int max = Math.Max(r, Math.Max(g, b));
        int min = Math.Min(r, Math.Min(g, b));
        int sat = max - min;
        if (max > 238 && sat <= 18) return true;              // paper white
        if (sat <= 18 && max >= 100 && max <= 238) return true; // grey watermark text
        return false;
    }

    public static Result Build(string path, int[] sizes, string previewPath, int previewUp)
    {
        int W, H;
        var buf = LoadArgb(path, out W, out H);

        // flood fill the background from the border; enclosed white areas (eye sclera) survive
        var bg = new bool[W * H];
        var q = new Queue<int>();
        for (int x = 0; x < W; x++) { q.Enqueue(x); q.Enqueue((H - 1) * W + x); }
        for (int y = 0; y < H; y++) { q.Enqueue(y * W); q.Enqueue(y * W + W - 1); }
        while (q.Count > 0)
        {
            int p = q.Dequeue();
            if (bg[p]) continue;
            int i = p * 4;
            if (!IsBg(buf, i)) continue;
            bg[p] = true;
            int py = p / W, px = p % W;
            if (px > 0) q.Enqueue(p - 1);
            if (px < W - 1) q.Enqueue(p + 1);
            if (py > 0) q.Enqueue(p - W);
            if (py < H - 1) q.Enqueue(p + W);
        }

        int minX = W, minY = H, maxX = -1, maxY = -1;
        for (int p = 0; p < W * H; p++)
        {
            if (bg[p]) { buf[p * 4 + 3] = 0; }
            else
            {
                buf[p * 4 + 3] = 255;
                int y = p / W, x = p % W;
                if (x < minX) minX = x; if (x > maxX) maxX = x;
                if (y < minY) minY = y; if (y > maxY) maxY = y;
            }
        }
        if (maxX < 0) throw new Exception("everything was classified as background: " + path);

        // square crop around the object, with a little breathing room
        int cw = maxX - minX + 1, ch = maxY - minY + 1;
        int side = (int)(Math.Max(cw, ch) * 1.04) + 2;
        int cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
        var crop = new Rectangle(cx - side / 2, cy - side / 2, side, side);

        using (var full = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        {
            var d = full.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            Marshal.Copy(buf, 0, d.Scan0, buf.Length);
            full.UnlockBits(d);

            var res = new Result { Sizes = sizes, Base64 = new string[sizes.Length] };
            res.BBox = string.Format("object {0}x{1}, crop square {2}px", cw, ch, side);

            var thumbs = new List<Bitmap>();
            for (int k = 0; k < sizes.Length; k++)
            {
                int n = sizes[k];
                using (var small = new Bitmap(n, n, PixelFormat.Format32bppArgb))
                {
                    using (var g = Graphics.FromImage(small))
                    {
                        g.Clear(Color.Transparent);
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.CompositingQuality = CompositingQuality.HighQuality;
                        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                        g.SmoothingMode = SmoothingMode.HighQuality;
                        g.DrawImage(full, new Rectangle(0, 0, n, n), crop, GraphicsUnit.Pixel);
                    }
                    thumbs.Add((Bitmap)small.Clone());

                    // premultiplied BGRA, which is what the overlay compositor wants
                    var dd = small.LockBits(new Rectangle(0, 0, n, n), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                    var px = new byte[n * n * 4];
                    Marshal.Copy(dd.Scan0, px, 0, px.Length);
                    for (int i = 0; i < px.Length; i += 4)
                    {
                        int a = px[i + 3];
                        px[i] = (byte)(px[i] * a / 255);
                        px[i + 1] = (byte)(px[i + 1] * a / 255);
                        px[i + 2] = (byte)(px[i + 2] * a / 255);
                    }
                    Marshal.Copy(px, 0, dd.Scan0, px.Length);
                    small.UnlockBits(dd);
                    res.Base64[k] = Convert.ToBase64String(px);
                }
            }

            // preview: every size, upscaled with nearest neighbour on a checkerboard
            int cell = sizes[sizes.Length - 1] * previewUp + 16;
            using (var prev = new Bitmap(cell * thumbs.Count, cell, PixelFormat.Format32bppArgb))
            using (var g = Graphics.FromImage(prev))
            {
                g.Clear(Color.FromArgb(255, 245, 245, 245));
                using (var cb = new SolidBrush(Color.FromArgb(255, 214, 214, 214)))
                    for (int y = 0; y < cell; y += 12)
                        for (int x = 0; x < cell * thumbs.Count; x += 12)
                            if (((x / 12) + (y / 12)) % 2 == 0) g.FillRectangle(cb, x, y, 12, 12);
                g.InterpolationMode = InterpolationMode.NearestNeighbor;
                g.PixelOffsetMode = PixelOffsetMode.Half;
                g.SmoothingMode = SmoothingMode.None;
                for (int k = 0; k < thumbs.Count; k++)
                {
                    int show = sizes[k] * previewUp;
                    int ox = k * cell + (cell - show) / 2, oy = (cell - show) / 2;
                    g.DrawImage(thumbs[k], new Rectangle(ox, oy, show, show));
                    using (var f = new Font("Consolas", 10))
                    using (var br = new SolidBrush(Color.Black))
                        g.DrawString(sizes[k] + "px", f, br, k * cell + 4, 2);
                }
                prev.Save(previewPath, ImageFormat.Png);
            }
            res.Preview = previewPath;
            return res;
        }
    }
}
'@

if ($PSVersionTable.PSEdition -eq 'Desktop') {
    Add-Type -TypeDefinition $cs -ReferencedAssemblies 'System.Drawing' -ErrorAction Stop
} else {
    $refs = @(
        (Join-Path $PSHOME 'System.Drawing.Common.dll'),
        (Join-Path $PSHOME 'System.Private.Windows.GdiPlus.dll'),
        (Join-Path $PSHOME 'System.Drawing.Primitives.dll')
    ) | Where-Object { Test-Path $_ }
    Add-Type -TypeDefinition $cs -ReferencedAssemblies $refs -ErrorAction Stop
}

function Convert-Sprite {
    param([string]$Path, [string]$Name, [string]$PreviewPath)
    $sizes = @(4, 6, 8, 12, 16, 22, 32)
    $r = [SpriteGen]::Build($Path, $sizes, $PreviewPath, 8)
    Write-Host "[$Name] $($r.BBox) -> preview $($r.Preview)"
    return $r
}

$flake = Convert-Sprite -Path 'E:\微信聊天记录\xwechat_files\wxid_qm85x25e8k2p22_f686\temp\RWTemp\2026-12\7a0ffab2ab6a6ff499e92686bb723552.jpg' -Name '雪花蛙' -PreviewPath 'D:\naiwa_is_coming\tools\preview_flake.png'
$blob  = Convert-Sprite -Path 'E:\微信聊天记录\xwechat_files\wxid_qm85x25e8k2p22_f686\temp\RWTemp\2026-12\a29d0e320862a9da3afb4c296e23a5b5.jpg' -Name '胖蛙' -PreviewPath 'D:\naiwa_is_coming\tools\preview_blob.png'

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('// 由 tools/GenSprites.ps1 生成：把两张 jpg 抠白底、压成多档尺寸、预乘 alpha 后内嵌。')
[void]$sb.AppendLine('// 运行时零解码、零第三方依赖，直接 Blit 到 BGRA 缓冲区。')
[void]$sb.AppendLine('namespace WinterIsComing;')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('sealed class Sprite')
[void]$sb.AppendLine('{')
[void]$sb.AppendLine('    public readonly int N;        // 边长（像素）')
[void]$sb.AppendLine('    public readonly byte[] Px;    // BGRA 预乘 alpha，长度 N*N*4')
[void]$sb.AppendLine('    public Sprite(int n, string b64) { N = n; Px = System.Convert.FromBase64String(b64); }')
[void]$sb.AppendLine('}')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('static class Sprites')
[void]$sb.AppendLine('{')

function Write-Array {
    param($Result, [string]$Field, [string]$Comment)
    [void]$script:sb.AppendLine("    // $Comment")
    [void]$script:sb.AppendLine("    public static readonly Sprite[] $Field =")
    [void]$script:sb.AppendLine('    {')
    for ($i = 0; $i -lt $Result.Sizes.Length; $i++) {
        [void]$script:sb.AppendLine("        new Sprite($($Result.Sizes[$i]), `"$($Result.Base64[$i])`"),")
    }
    [void]$script:sb.AppendLine('    };')
    [void]$script:sb.AppendLine('')
}

Write-Array -Result $flake -Field 'Flake' -Comment '黄色雪花蛙（飘落主粒子，也用作托盘图标）'
Write-Array -Result $blob  -Field 'Frog'  -Comment '胖奶蛙（近景粒子，圆乎乎的）'
[void]$sb.AppendLine('    public static readonly Sprite Icon = Flake[6];   // 32px')
[void]$sb.AppendLine('    public static readonly Sprite IconSmall = Flake[4];   // 16px')
[void]$sb.AppendLine('}')
[void]$sb.AppendLine('')

$out = 'D:\naiwa_is_coming\windows\Sprites.cs'
[IO.File]::WriteAllText($out, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
Write-Host "写入 $out  $([math]::Round((Get-Item $out).Length/1KB,1)) KB"
