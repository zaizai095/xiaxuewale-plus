$ErrorActionPreference = 'Stop'
$path = 'D:\naiwa_is_coming\windows\Program.cs'
$t = [IO.File]::ReadAllText($path, [Text.UTF8Encoding]::new($false)).Replace("`r`n", "`n")
$fail = @()

function Rep([string]$tag, [string]$old, [string]$new) {
    if (-not $script:t.Contains($old)) { $script:fail += $tag; return }
    $script:t = $script:t.Replace($old, $new)
}

$newMethods = @'
    // 把预乘 alpha 的贴图按任意尺寸双线性缩放后混合进缓冲区（奶蛙球会随半径连续变大，固定档位会跳变）
    static void BlitScaled(uint* buf, int bw, int bh, Sprite[] set, float cx, float cy, float w, float h, float alpha)
    {
        int W = (int)(w + 0.5f), H = (int)(h + 0.5f);
        if (W < 1 || H < 1) return;
        Sprite sp = set[set.Length - 1];
        foreach (var c in set) if (c.N >= W && c.N >= H) { sp = c; break; }
        int n = sp.N; byte[] px = sp.Px;
        int ox = (int)MathF.Round(cx - W * 0.5f), oy = (int)MathF.Round(cy - H * 0.5f);
        for (int y = 0; y < H; y++)
        {
            int dy = oy + y;
            if (dy < 0 || dy >= bh) continue;
            float sy = (y + 0.5f) * n / H - 0.5f;
            if (sy < 0) sy = 0; else if (sy > n - 1) sy = n - 1;
            int y0 = (int)sy, y1 = y0 + 1 < n ? y0 + 1 : n - 1;
            float fy = sy - y0;
            uint* row = buf + (long)dy * bw;
            for (int x = 0; x < W; x++)
            {
                int dx = ox + x;
                if (dx < 0 || dx >= bw) continue;
                float sx = (x + 0.5f) * n / W - 0.5f;
                if (sx < 0) sx = 0; else if (sx > n - 1) sx = n - 1;
                int x0 = (int)sx, x1 = x0 + 1 < n ? x0 + 1 : n - 1;
                float fx = sx - x0;
                int i00 = (y0 * n + x0) * 4, i01 = (y0 * n + x1) * 4;
                int i10 = (y1 * n + x0) * 4, i11 = (y1 * n + x1) * 4;
                float w00 = (1 - fx) * (1 - fy), w01 = fx * (1 - fy), w10 = (1 - fx) * fy, w11 = fx * fy;
                float a = px[i00 + 3] * w00 + px[i01 + 3] * w01 + px[i10 + 3] * w10 + px[i11 + 3] * w11;
                float sa = a / 255f * alpha;
                if (sa <= 0.004f) continue;
                float sb = px[i00] * w00 + px[i01] * w01 + px[i10] * w10 + px[i11] * w11;
                float sg = px[i00 + 1] * w00 + px[i01 + 1] * w01 + px[i10 + 1] * w10 + px[i11 + 1] * w11;
                float sr = px[i00 + 2] * w00 + px[i01 + 2] * w01 + px[i10 + 2] * w10 + px[i11 + 2] * w11;
                float inv = 1 - sa;
                uint d = row[dx];
                uint nb = (uint)MathF.Min(255, sb * alpha + (d & 0xFF) * inv + 0.5f);
                uint ng = (uint)MathF.Min(255, sg * alpha + ((d >> 8) & 0xFF) * inv + 0.5f);
                uint nr = (uint)MathF.Min(255, sr * alpha + ((d >> 16) & 0xFF) * inv + 0.5f);
                uint na = (uint)MathF.Min(255, sa * 255 + (d >> 24) * inv + 0.5f);
                row[dx] = (na << 24) | (nr << 16) | (ng << 8) | nb;
            }
        }
    }

    // 奶蛙球：贴图按直径缩放绘制
    public static void Ball(uint* buf, int bw, int bh, Snowball ball, float s)
    {
        if (ball.Decor != 0) return;                 // 组成雪人的三只由 Snowman() 整只画
        float R = ball.R * s;
        BlitScaled(buf, bw, bh, Sprites.Ball, ball.X * s, ball.Y * s, R * 2f, R * 2f, 1f);
    }

    // 三球叠成的雪人：一张整图，底边踩在最小那只球的底部
    static void Snowman(uint* buf, int bw, int bh, Snowball head, float s)
    {
        var mid = head.Below;
        var bot = mid == null ? null : mid.Below;
        if (bot == null) return;
        float cx = (head.X + mid.X + bot.X) / 3f * s;
        float topY = (head.Y - head.R) * s;
        float botY = (bot.Y + bot.R) * s;
        float hgt = MathF.Max(10, botY - topY);
        float wid = hgt * 0.78f;
        BlitScaled(buf, bw, bh, Sprites.Snowman, cx, (topY + botY) * 0.5f, wid, hgt, 1f);
    }
'@

# 用正则整段替换旧的 Ball 方法（从注释到方法结尾）
$pattern = '    // A snowball: white with a soft blue-grey shade toward the lower right, a highlight top-left,\n    // and little specks that turn as it rolls\n    public static void Ball\(uint\* buf, int bw, int bh, Snowball ball, float s\)\n    \{\n.*?\n    \}\n'
$re = New-Object System.Text.RegularExpressions.Regex($pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
if (-not $re.IsMatch($t)) { Write-Host '未匹配到 Ball 方法'; exit 1 }
$t = $re.Replace($t, $newMethods + "`n", 1)

# 雪人绘制需要两个临时列表
Rep 'lists' `
'    static readonly List<Snowball> drawOrder = new();' `
'    static readonly List<Snowball> drawOrder = new();
    static readonly List<Snowball> snowmen = new();
    static readonly List<Snowball> stacked = new();'

# 世界绘制：整组雪人单独画，跳过组成它的三只球
Rep 'world-balls' `
'        foreach (var b in drawOrder) Ball(buf, bw, bh, b, s);' `
'        snowmen.Clear(); stacked.Clear();
        foreach (var b in drawOrder)
            if (b.Decor == 1 && b.Below != null && b.Below.Below != null)
            {
                snowmen.Add(b);
                stacked.Add(b); stacked.Add(b.Below); stacked.Add(b.Below.Below);
            }
        foreach (var b in drawOrder) if (!stacked.Contains(b)) Ball(buf, bw, bh, b, s);
        foreach (var h in snowmen) Snowman(buf, bw, bh, h, s);'

if ($fail.Count -gt 0) { Write-Host "未匹配: $($fail -join ', ')"; exit 1 }
[IO.File]::WriteAllText($path, $t.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
Write-Host "Program.cs 已接入贴图球与整只雪人，$([math]::Round((Get-Item $path).Length/1KB,1)) KB"
