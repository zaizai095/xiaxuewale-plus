$ErrorActionPreference = 'Stop'

$cs = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public class SpriteGen3
{
    public class Result
    {
        public string[] Base64;
        public int[] Sizes;
        public string BBox;
        public float Aspect;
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

    // 这张图的底是蓝紫色的噪点背景：蓝明显多于红就算背景；奶黄本体、红围巾、绿眼睛都不会被吃掉
    static bool IsBg(byte[] buf, int i)
    {
        int b = buf[i], g = buf[i + 1], r = buf[i + 2];
        if (b - r > 22) return true;                 // 蓝底
        if (b > 120 && b - r > 10 && g > r) return true;
        return false;
    }

    public static Result Build(string path, int[] sizes, string previewPath, int cropBottom, float squashY)
    {
        int W, H;
        var buf = LoadArgb(path, out W, out H);
        int usable = Math.Min(H, cropBottom);        // 底部的黄色雪坡（别的蛙）直接切掉
        var active = new bool[W * H];
        for (int y = 0; y < usable; y++) for (int x = 0; x < W; x++) active[y * W + x] = true;

        var bg = new bool[W * H];
        var q = new Queue<int>();
        for (int x = 0; x < W; x++) { q.Enqueue(x); q.Enqueue((usable - 1) * W + x); }
        for (int y = 0; y < usable; y++) { q.Enqueue(y * W); q.Enqueue(y * W + W - 1); }
        while (q.Count > 0)
        {
            int p = q.Dequeue();
            if (bg[p]) continue;
            if (!IsBg(buf, p * 4)) continue;
            bg[p] = true;
            int py = p / W, px = p % W;
            if (px > 0) q.Enqueue(p - 1);
            if (px < W - 1) q.Enqueue(p + 1);
            if (py > 0) q.Enqueue(p - W);
            if (py < usable - 1) q.Enqueue(p + W);
        }
        for (int y = usable; y < H; y++) for (int x = 0; x < W; x++) bg[y * W + x] = true;

        // 只保留最大的一块（背景里的白雪花、杂点都被丢掉）
        var comp = new int[W * H];
        int bestId = 0, bestArea = 0, nextId = 0;
        var q2 = new Queue<int>();
        for (int p0 = 0; p0 < W * H; p0++)
        {
            if (bg[p0] || comp[p0] != 0) continue;
            nextId++;
            int area = 0;
            q2.Enqueue(p0); comp[p0] = nextId;
            while (q2.Count > 0)
            {
                int p = q2.Dequeue(); area++;
                int py = p / W, px = p % W;
                for (int k = 0; k < 4; k++)
                {
                    int nx = px + (k == 0 ? -1 : k == 1 ? 1 : 0), ny = py + (k == 2 ? -1 : k == 3 ? 1 : 0);
                    if (nx < 0 || ny < 0 || nx >= W || ny >= usable) continue;
                    int np = ny * W + nx;
                    if (bg[np] || comp[np] != 0) continue;
                    comp[np] = nextId; q2.Enqueue(np);
                }
            }
            if (area > bestArea) { bestArea = area; bestId = nextId; }
        }
        for (int p = 0; p < W * H; p++) if (!bg[p] && comp[p] != bestId) bg[p] = true;

        // 收紧一圈，去掉和背景混色的那层像素
        var inner = new bool[W * H];
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++)
            {
                int p = y * W + x;
                if (bg[p]) continue;
                bool keep = true;
                for (int dy = -1; dy <= 1 && keep; dy++)
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        int nx = x + dx, ny = y + dy;
                        if (nx < 0 || ny < 0 || nx >= W || ny >= H || bg[ny * W + nx]) { keep = false; break; }
                    }
                inner[p] = keep;
            }

        // 内侧颜色向外扩 6px，降采样时边缘不会混进蓝色
        var rad = new int[W * H];
        for (int p = 0; p < W * H; p++) rad[p] = inner[p] ? 1 : 0;
        for (int pass = 0; pass < 6; pass++)
        {
            var next = (int[])rad.Clone();
            for (int y = 1; y < H - 1; y++)
                for (int x = 1; x < W - 1; x++)
                {
                    int p = y * W + x;
                    if (rad[p] != 0) continue;
                    int src = -1;
                    if (rad[p - 1] != 0) src = p - 1;
                    else if (rad[p + 1] != 0) src = p + 1;
                    else if (rad[p - W] != 0) src = p - W;
                    else if (rad[p + W] != 0) src = p + W;
                    if (src < 0) continue;
                    buf[p * 4] = buf[src * 4];
                    buf[p * 4 + 1] = buf[src * 4 + 1];
                    buf[p * 4 + 2] = buf[src * 4 + 2];
                    next[p] = 2;
                }
            rad = next;
        }

        int minX = W, minY = H, maxX = -1, maxY = -1;
        for (int p = 0; p < W * H; p++)
        {
            if (inner[p])
            {
                buf[p * 4 + 3] = 255;
                int y = p / W, x = p % W;
                if (x < minX) minX = x; if (x > maxX) maxX = x;
                if (y < minY) minY = y; if (y > maxY) maxY = y;
            }
            else buf[p * 4 + 3] = 0;
        }
        if (maxX < 0) throw new Exception("全部被判定为背景: " + path);

        int cw = maxX - minX + 1, ch = maxY - minY + 1;
        int side = (int)(Math.Max(cw, ch) * 1.02) + 2;
        int ccx = (minX + maxX) / 2, ccy = (minY + maxY) / 2;
        var crop = new Rectangle(ccx - side / 2, ccy - side / 2, side, side);

        using (var full = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        {
            var d = full.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            Marshal.Copy(buf, 0, d.Scan0, buf.Length);
            full.UnlockBits(d);

            var res = new Result { Sizes = sizes, Base64 = new string[sizes.Length] };
            res.Aspect = cw / (float)ch / squashY;
            res.BBox = string.Format("{0}x{1}, 裁切 {2}px, 宽高比 {3:0.000}", cw, ch, side, res.Aspect);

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
                        g.DrawImage(full, new Rectangle(0, n - (int)(n * squashY), n, (int)(n * squashY)), crop, GraphicsUnit.Pixel);
                    }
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
                    small.Save(previewPath + "." + n + ".png", ImageFormat.Png);
                }
            }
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

$tmp = 'D:\naiwa_is_coming\tools\spritetmp'
New-Item -ItemType Directory -Path $tmp -Force > $null

$snow = [SpriteGen3]::Build("D:\naiwa_is_coming\tools\newfrog.png", @(96,128,160,224,320), "$tmp\stand", 134, 0.82)
Write-Host "[站立奶蛙] $($snow.BBox)"

# 只替换 Sprites.cs 里的 Snowman 段，其余贴图原样保留
$out = 'D:\naiwa_is_coming\windows\Sprites.cs'
$text = [IO.File]::ReadAllText($out)

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('    // 站立的大奶蛙（红围巾、大圆肚），整只缩放绘制；三球叠成的一键铺满都用这一张')
[void]$sb.AppendLine('    public static readonly Sprite[] Snowman =')
[void]$sb.AppendLine('    {')
for ($i = 0; $i -lt $snow.Sizes.Length; $i++) {
    [void]$sb.AppendLine("        new Sprite($($snow.Sizes[$i]), `"$($snow.Base64[$i])`"),")
}
[void]$sb.AppendLine('    };')

$pattern = '(?s)    // [^\r\n]*\r?\n    public static readonly Sprite\[\] Snowman =\s*\{.*?\};'
$rx = New-Object System.Text.RegularExpressions.Regex($pattern)
if (-not $rx.IsMatch($text)) { throw 'Sprites.cs 中没找到 Snowman 段' }
$text = $rx.Replace($text, $sb.ToString().TrimEnd(), 1)
[IO.File]::WriteAllText($out, $text, (New-Object System.Text.UTF8Encoding($true)))
Write-Host "写入 $out  $([math]::Round((Get-Item $out).Length/1KB,1)) KB  aspect=$([math]::Round($snow.Aspect,3))"