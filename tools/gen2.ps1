$ErrorActionPreference = 'Stop'

$cs = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public class SpriteGen
{
    public class Result
    {
        public string[] Base64;
        public int[] Sizes;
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

    // 背景 = 白纸 + 纸上那层浅灰（水印字、投影），黄/奶油/橄榄色的本体不会被吃掉
    static bool IsBg(byte[] buf, int i)
    {
        int b = buf[i], g = buf[i + 1], r = buf[i + 2];
        int max = Math.Max(r, Math.Max(g, b));
        int min = Math.Min(r, Math.Min(g, b));
        int sat = max - min;
        if (max > 238 && sat <= 18) return true;              // 纯白纸
        if (sat <= 18 && max >= 100) return true;             // 中性灰阴影
        if (sat <= 62 && max >= 185) return true;             // 带暖调的柔和投影
        return false;
    }

    public static Result Build(string path, int[] sizes, string previewPath, int previewUp, float squashY = 1f)
    {
        int W, H;
        var buf = LoadArgb(path, out W, out H);

        var bg = new bool[W * H];
        var q = new Queue<int>();
        for (int x = 0; x < W; x++) { q.Enqueue(x); q.Enqueue((H - 1) * W + x); }
        for (int y = 0; y < H; y++) { q.Enqueue(y * W); q.Enqueue(y * W + W - 1); }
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
            if (py < H - 1) q.Enqueue(p + W);
        }

        // 只保留最大的一块，去掉残留的投影碎片和水印字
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
                    if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue;
                    int np = ny * W + nx;
                    if (bg[np] || comp[np] != 0) continue;
                    comp[np] = nextId; q2.Enqueue(np);
                }
            }
            if (area > bestArea) { bestArea = area; bestId = nextId; }
        }
        for (int p = 0; p < W * H; p++) if (!bg[p] && comp[p] != bestId) bg[p] = true;

        // 1) 收紧一圈：贴着背景的那层像素混了白纸颜色，整圈削掉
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

        // 2) 把内侧颜色向外扩 6px 填进透明区，降采样时轮廓边缘就不会混进白色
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
            res.BBox = string.Format("{0}x{1}, 裁切 {2}px, 宽高比 {3:0.000}", cw, ch, side, (cw / (float)ch) / squashY);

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

$flake = [SpriteGen]::Build('E:\微信聊天记录\xwechat_files\wxid_qm85x25e8k2p22_f686\temp\RWTemp\2026-12\7a0ffab2ab6a6ff499e92686bb723552.jpg', @(4,6,8,12,16,22,32), "$tmp\flake", 8)
Write-Host "[雪花蛙] $($flake.BBox)"
$blob = [SpriteGen]::Build('E:\微信聊天记录\xwechat_files\wxid_qm85x25e8k2p22_f686\temp\RWTemp\2026-12\a29d0e320862a9da3afb4c296e23a5b5.jpg', @(4,6,8,12,16,22,32), "$tmp\blob", 8)
Write-Host "[胖蛙] $($blob.BBox)"
$ball = [SpriteGen]::Build('C:\Users\Administrator\AppData\Local\Doubao\User Data\ClipboardTemp\a56cb60c-54f9-4ef8-a141-8747934a8e7a.png', @(128), "$tmp\ball", 3)
Write-Host "[奶蛙球] $($ball.BBox)"
$snow = [SpriteGen]::Build('C:\Users\Administrator\AppData\Local\Doubao\User Data\ClipboardTemp\4049f521-b0b6-4682-aa21-c15f6de6e708.png', @(320), "$tmp\snowman", 2, 0.78)
Write-Host "[雪人奶蛙] $($snow.BBox)"

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('// 由 tools/gen2.ps1 生成：把四张图抠白底、压成目标尺寸、预乘 alpha 后内嵌。')
[void]$sb.AppendLine('// 运行时零解码、零第三方依赖：小粒子走 Blit（不对齐缩放），球和雪人走 BlitScaled（双线性）。')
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
Write-Array -Result $blob  -Field 'Frog'  -Comment '胖奶蛙（近景粒子）'
Write-Array -Result $ball  -Field 'Ball'  -Comment '奶蛙球（滚动的雪球），缩放绘制'
Write-Array -Result $snow  -Field 'Snowman' -Comment '三球叠成的大奶蛙（戴红围巾），整只缩放绘制'
[void]$sb.AppendLine('    public static readonly Sprite Icon = Flake[6];        // 32px')
[void]$sb.AppendLine('    public static readonly Sprite IconSmall = Flake[4];   // 16px')
[void]$sb.AppendLine('}')
[void]$sb.AppendLine('')

$out = 'D:\naiwa_is_coming\windows\Sprites.cs'
[IO.File]::WriteAllText($out, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
Write-Host "写入 $out  $([math]::Round((Get-Item $out).Length/1KB,1)) KB"
