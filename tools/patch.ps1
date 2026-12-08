$ErrorActionPreference = 'Stop'
$path = 'D:\naiwa_is_coming\windows\Program.cs'
$script:src = [IO.File]::ReadAllText($path, [Text.UTF8Encoding]::new($false))
$script:src = $script:src.Replace("`r`n", "`n")   # 统一成 LF 再匹配，写回时还原 CRLF
$script:fail = New-Object System.Collections.ArrayList

function Rep([string]$tag, [string]$old, [string]$new) {
    if (-not $script:src.Contains($old)) { [void]$script:fail.Add($tag); return }
    $script:src = $script:src.Replace($old, $new)
}

# ---------- 1. 顶部说明 ----------
Rep 'header' @'
// WinterIsComing for Windows — snow on your desktop.
'@ @'
// 奶蛙来了 for Windows — 一群奶蛙落在你的桌面上。
// 基于 yike-shi/WINTER_IS_COMING 的 Windows 版二改（MIT License，原作者版权见 LICENSE）。
'@

# ---------- 2. 配色常量 ----------
Rep 'palette' @'
    public const float BulbCore = 5.5f;            // size of a bulb's bright center
'@ @'
    public const float BulbCore = 5.5f;            // size of a bulb's bright center

    // ---- 奶蛙配色 ----
    public static readonly (float r, float g, float b)
        BodyLo = (0.93f, 0.77f, 0.34f),            // 身体暗部
        Belly  = (1.00f, 0.97f, 0.84f),            // 奶油肚皮
        EyeWhite = (1.00f, 1.00f, 1.00f),
        Pupil  = (0.10f, 0.12f, 0.08f),
        Blush  = (1.00f, 0.60f, 0.62f),
        PileShade = (0.80f, 0.65f, 0.26f);         // 奶蛙堆底部的暖色阴影
'@

# ---------- 3. Flake 增加贴图变体 ----------
Rep 'flake-variant' @'
    public float IgnoreUntil;
}
'@ @'
    public float IgnoreUntil;
    public int Variant;              // 0 = 黄色雪花蛙, 1 = 胖奶蛙
}
'@

Rep 'spawn-variant' @'
        f.WindFactor = L.Wind;
'@ @'
        f.WindFactor = L.Wind;
        f.Variant = Rnd.F(0, 1) < 0.62f ? 0 : 1;   // 多数是雪花蛙，少数是胖奶蛙
'@

# ---------- 4. 粒子改用贴图 ----------
Rep 'world-far' @'
        foreach (var f in w.Flakes) if (!f.Clump && f.Layer < 2) Disc(buf, bw, bh, f.X * s, f.Y * s, f.Size * 1.1f * s, f.Alpha);
'@ @'
        foreach (var f in w.Flakes) if (!f.Clump && f.Layer < 2) FlakeSprite(buf, bw, bh, f.X * s, f.Y * s, f.Size * 2.2f * s, f.Alpha, f.Variant);
'@

Rep 'world-near' @'
        foreach (var f in w.Flakes) if (f.Clump || f.Layer == 2) Disc(buf, bw, bh, f.X * s, f.Y * s, f.Size * 1.1f * s, f.Alpha);
'@ @'
        foreach (var f in w.Flakes) if (f.Clump || f.Layer == 2) FlakeSprite(buf, bw, bh, f.X * s, f.Y * s, f.Size * 2.2f * s, f.Alpha, f.Clump ? 1 : f.Variant);
'@

# ---------- 5. 雪丘 -> 奶蛙堆 ----------
Rep 'pile-comment' @'
    // A pile: white mound above its edge with a thin blue-grey shadow just below it
'@ @'
    // 奶蛙堆：奶黄色的小丘（顶部奶油色、底部渐暖），脊线上一路坐着一张张小奶蛙脸
'@

Rep 'pile-shadow' @'
                Blend(buf + (long)y * bw + px, 0.9f * cov, 0.70f, 0.78f, 0.92f);
'@ @'
                Blend(buf + (long)y * bw + px, 0.9f * cov, Cfg.PileShade.r, Cfg.PileShade.g, Cfg.PileShade.b);
'@

Rep 'pile-body' @'
                Blend(buf + (long)y * bw + px, 0.97f * cov, 1, 1, 1);
'@ @'
                float kk = (y - yTop) / MathF.Max(1f, baseY - yTop);   // 0 顶部 -> 1 底部
                Blend(buf + (long)y * bw + px, 0.97f * cov, 1.00f - 0.07f * kk, 0.96f - 0.16f * kk, 0.76f - 0.40f * kk);
'@

Rep 'pile-faces' @'
        }
    }


    // Soft round glow in any color (same profile as a flake)
'@ @'
        }

        // 脊线上每隔一段坐一张小奶蛙脸
        float faceStep = 44 * s;
        for (float fx = px0 + faceStep * 0.5f; fx < px1; fx += faceStep)
        {
            int fx0 = (int)fx;
            float u0 = ((fx0 + 0.5f) / s - p.MinX) / Cfg.ColW - 0.5f;
            int c0 = (int)MathF.Floor(u0);
            float fr0 = u0 - c0;
            int ca0 = Math.Clamp(c0, 0, p.Count - 1), cb0 = Math.Clamp(c0 + 1, 0, p.Count - 1);
            if (p.Occ[fr0 < 0.5f ? ca0 : cb0]) continue;
            float h0 = (p.H[ca0] * (1 - fr0) + p.H[cb0] * fr0) * s;
            if (h0 < 11 * s) continue;
            Face(buf, bw, bh, fx0, baseY - h0 + 4 * s, MathF.Min(h0 * 0.60f, 15 * s));
        }
    }


    // Soft round glow in any color (same profile as a flake)
'@

# ---------- 6. 新增 Ellipse / Face / Blit / FlakeSprite ----------
Rep 'helpers' @'
    // A snowball: white with a soft blue-grey shade toward the lower right, a highlight top-left,
'@ @'
    // 椭圆（圆心 + 两个半径）
    static void Ellipse(uint* buf, int bw, int bh, float cx, float cy, float rx, float ry,
                        float r, float g, float b, float alpha = 1)
    {
        if (rx <= 0 || ry <= 0) return;
        float k = MathF.Min(rx, ry);
        Fill(buf, bw, bh, cx - rx, cy - ry, cx + rx, cy + ry, (x, y) =>
        {
            float nx = (x + 0.5f - cx) / rx, ny = (y + 0.5f - cy) / ry;
            return (MathF.Sqrt(nx * nx + ny * ny) - 1) * k;
        }, alpha, r, g, b);
    }

    // 小奶蛙脸：两只凸出的眼睛（眼白 + 黑瞳 + 高光）加腮红
    static void Face(uint* buf, int bw, int bh, float cx, float cy, float u)
    {
        foreach (float sx in new[] { -1f, 1f })
        {
            float ex = cx + sx * u * 0.40f, ey = cy - u * 0.10f;
            Circle(buf, bw, bh, ex, ey, u * 0.30f, Cfg.EyeWhite.r, Cfg.EyeWhite.g, Cfg.EyeWhite.b);
            Circle(buf, bw, bh, ex + sx * u * 0.03f, ey + u * 0.02f, u * 0.17f, Cfg.Pupil.r, Cfg.Pupil.g, Cfg.Pupil.b);
            Circle(buf, bw, bh, ex - u * 0.08f, ey - u * 0.09f, MathF.Max(0.5f, u * 0.06f), 1, 1, 1);
        }
        foreach (float sx in new[] { -1f, 1f })
            Circle(buf, bw, bh, cx + sx * u * 0.82f, cy + u * 0.26f, u * 0.20f,
                   Cfg.Blush.r, Cfg.Blush.g, Cfg.Blush.b, 0.42f);
    }

    // 把预乘 alpha 的贴图混合到缓冲区，中心落在 (cx, cy)
    static void Blit(uint* buf, int bw, int bh, Sprite sp, float cx, float cy, float alpha)
    {
        int n = sp.N;
        int ox = (int)MathF.Round(cx - n * 0.5f), oy = (int)MathF.Round(cy - n * 0.5f);
        for (int y = 0; y < n; y++)
        {
            int dy = oy + y;
            if (dy < 0 || dy >= bh) continue;
            uint* row = buf + (long)dy * bw;
            for (int x = 0; x < n; x++)
            {
                int dx = ox + x;
                if (dx < 0 || dx >= bw) continue;
                int i = (y * n + x) * 4;
                float sa = sp.Px[i + 3] / 255f * alpha;
                if (sa <= 0.004f) continue;
                float inv = 1 - sa;
                uint d = row[dx];
                uint nb = (uint)MathF.Min(255, sp.Px[i] * alpha + (d & 0xFF) * inv + 0.5f);
                uint ng = (uint)MathF.Min(255, sp.Px[i + 1] * alpha + ((d >> 8) & 0xFF) * inv + 0.5f);
                uint nr = (uint)MathF.Min(255, sp.Px[i + 2] * alpha + ((d >> 16) & 0xFF) * inv + 0.5f);
                uint na = (uint)MathF.Min(255, sa * 255 + (d >> 24) * inv + 0.5f);
                row[dx] = (na << 24) | (nr << 16) | (ng << 8) | nb;
            }
        }
    }

    // 按需要的直径挑一档最接近的贴图（贴图是有限几档，挑最近的一档避免实时缩放）
    static void FlakeSprite(uint* buf, int bw, int bh, float x, float y, float diam, float alpha, int variant)
    {
        var set = variant == 1 ? Sprites.Frog : Sprites.Flake;
        int k = 0;
        while (k < set.Length - 1 && set[k].N < diam) k++;
        Blit(buf, bw, bh, set[k], x, y, alpha);
    }

    // A snowball: white with a soft blue-grey shade toward the lower right, a highlight top-left,
'@

# ---------- 7. 雪球 -> 奶蛙球 ----------
Rep 'ball-shade' @'
                float u = MathF.Sqrt((px - hx) * (px - hx) + (py - hy) * (py - hy)) / (R * 1.1f);
                float rr, gg, bb;
                if (u < 0.55f) { float k = u / 0.55f; rr = 1 - 0.06f * k; gg = 1 - 0.04f * k; bb = 1; }
                else { float k = Math.Clamp((u - 0.55f) / 0.45f, 0, 1); rr = 0.94f - 0.26f * k; gg = 0.96f - 0.21f * k; bb = 1 - 0.12f * k; }
                Blend(row + x, cov, rr, gg, bb);
'@ @'
                float lit = Math.Clamp(1 - MathF.Sqrt((px - hx) * (px - hx) + (py - hy) * (py - hy)) / (R * 1.7f), 0, 1);
                Blend(row + x, cov, 0.91f + 0.09f * lit, 0.76f + 0.16f * lit, 0.33f + 0.33f * lit);
'@

Rep 'ball-face' @'
        foreach (var sp in ball.Specks)
        {
            float a = sp.Ang + ball.Rot;
            float sx = cx + MathF.Cos(a) * sp.Dist * R, sy = cy + MathF.Sin(a) * sp.Dist * R;
            Circle(buf, bw, bh, sx, sy, MathF.Max(0.6f, sp.Size * R), 0.66f, 0.73f, 0.87f, sp.Alpha);
        }
        if (ball.Decor == 1) Head(buf, bw, bh, cx, cy, R, s);
        else if (ball.Decor == 2) Body(buf, bw, bh, cx, cy, R, s);
'@ @'
        if (ball.Decor == 0)
        {
            // 奶油肚皮 + 小奶蛙脸
            Ellipse(buf, bw, bh, cx, cy + R * 0.34f, R * 0.62f, R * 0.50f, Cfg.Belly.r, Cfg.Belly.g, Cfg.Belly.b, 0.95f);
            Face(buf, bw, bh, cx, cy - R * 0.16f, R * 0.78f);
        }
        else if (ball.Decor == 1) Head(buf, bw, bh, cx, cy, R, s);
        else if (ball.Decor == 2) Body(buf, bw, bh, cx, cy, R, s);
'@

# ---------- 8. 雪人头/身体 -> 大奶蛙 ----------
Rep 'head' @'
    // Snowman head: coal eyes, carrot nose, smile, red scarf
    static void Head(uint* buf, int bw, int bh, float cx, float cy, float R, float s)
    {
        foreach (float sx in new[] { -1f, 1f })
            Circle(buf, bw, bh, cx + sx * R * 0.3f, cy - R * 0.22f, MathF.Max(s, R * 0.09f), 0.08f, 0.08f, 0.08f);
        Triangle(buf, bw, bh, cx + R * 0.02f, cy - R * 0.06f, cx + R * 0.75f, cy + R * 0.04f, cx + R * 0.02f, cy + R * 0.12f,
                 0.96f, 0.52f, 0.13f);
        for (int k = 0; k < 5; k++)
        {
            float a = MathF.PI * (1.2f + 0.15f * k);
            Circle(buf, bw, bh, cx + MathF.Cos(a) * R * 0.42f, cy - MathF.Sin(a) * R * 0.42f + R * 0.05f,
                   MathF.Max(0.7f * s, R * 0.05f), 0.1f, 0.1f, 0.1f);
        }
        RoundRect(buf, bw, bh, cx, cy + R * 0.83f, R * 0.85f, R * 0.15f, R * 0.12f, 0, cx, cy, 0.82f, 0.16f, 0.18f);
        RoundRect(buf, bw, bh, cx + R * 0.44f, cy + R * 1.2f, R * 0.14f, R * 0.35f, R * 0.08f, 0.15f, cx, cy, 0.82f, 0.16f, 0.18f);
    }
'@ @'
    // 大奶蛙的头：凸出的大眼睛、笑脸、腮红，脖子上围一条红围巾
    static void Head(uint* buf, int bw, int bh, float cx, float cy, float R, float s)
    {
        // 脸颊/下巴的奶油色
        Ellipse(buf, bw, bh, cx, cy + R * 0.42f, R * 0.52f, R * 0.36f, Cfg.Belly.r, Cfg.Belly.g, Cfg.Belly.b, 0.80f);
        // 特大号眼睛：眼白 + 绿虹膜 + 黑瞳 + 高光
        foreach (float sx in new[] { -1f, 1f })
        {
            float ex = cx + sx * R * 0.38f, ey = cy - R * 0.26f;
            Circle(buf, bw, bh, ex, ey, R * 0.30f, Cfg.EyeWhite.r, Cfg.EyeWhite.g, Cfg.EyeWhite.b);
            Circle(buf, bw, bh, ex, ey, R * 0.20f, 0.46f, 0.68f, 0.36f);
            Circle(buf, bw, bh, ex + sx * R * 0.02f, ey + R * 0.01f, R * 0.13f, Cfg.Pupil.r, Cfg.Pupil.g, Cfg.Pupil.b);
            Circle(buf, bw, bh, ex - R * 0.09f, ey - R * 0.10f, MathF.Max(0.6f * s, R * 0.06f), 1, 1, 1);
        }
        // 微笑
        for (int k = 0; k < 7; k++)
        {
            float t = k / 6f, a = MathF.PI * (1.15f + 0.70f * t);
            Circle(buf, bw, bh, cx + MathF.Cos(a) * R * 0.36f, cy - MathF.Sin(a) * R * 0.16f + R * 0.34f,
                   MathF.Max(0.7f * s, R * 0.05f), 0.35f, 0.22f, 0.10f, 0.85f);
        }
        // 腮红
        foreach (float sx in new[] { -1f, 1f })
            Circle(buf, bw, bh, cx + sx * R * 0.62f, cy + R * 0.14f, R * 0.20f,
                   Cfg.Blush.r, Cfg.Blush.g, Cfg.Blush.b, 0.45f);
        // 红围巾：围一圈 + 垂下的一截
        RoundRect(buf, bw, bh, cx, cy + R * 0.88f, R * 0.92f, R * 0.15f, R * 0.12f, 0, cx, cy, 0.82f, 0.16f, 0.18f);
        RoundRect(buf, bw, bh, cx + R * 0.50f, cy + R * 1.24f, R * 0.14f, R * 0.34f, R * 0.08f, 0.15f, cx, cy, 0.82f, 0.16f, 0.18f);
    }
'@

Rep 'body' @'
    // Snowman body: three buttons and two stick arms
    static void Body(uint* buf, int bw, int bh, float cx, float cy, float B, float s)
    {
        for (int k = 0; k < 3; k++)
            Circle(buf, bw, bh, cx, cy - B * (0.35f - 0.33f * k), MathF.Max(0.8f * s, B * 0.07f), 0.08f, 0.08f, 0.08f);
        float lw = MathF.Max(1.2f * s, B * 0.09f);
        foreach (float sx in new[] { -1f, 1f })
        {
            Line(buf, bw, bh, cx + sx * B * 0.85f, cy - B * 0.15f, cx + sx * B * 1.75f, cy - B * 0.65f, lw, 0.42f, 0.28f, 0.16f);
            Line(buf, bw, bh, cx + sx * B * 1.4f, cy - B * 0.45f, cx + sx * B * 1.55f, cy - B * 0.85f, lw, 0.42f, 0.28f, 0.16f);
        }
    }
'@ @'
    // 大奶蛙的身体：奶油肚皮 + 两只交叠的小手
    static void Body(uint* buf, int bw, int bh, float cx, float cy, float B, float s)
    {
        Ellipse(buf, bw, bh, cx, cy + B * 0.08f, B * 0.66f, B * 0.56f, Cfg.Belly.r, Cfg.Belly.g, Cfg.Belly.b, 0.92f);
        float lw = MathF.Max(2.0f * s, B * 0.17f);
        foreach (float sx in new[] { -1f, 1f })
            Line(buf, bw, bh, cx + sx * B * 0.82f, cy + B * 0.26f, cx + sx * B * 0.26f, cy + B * 0.54f, lw,
                 Cfg.BodyLo.r, Cfg.BodyLo.g, Cfg.BodyLo.b, 0.95f);
    }
'@

# ---------- 9. 托盘图标 -> 雪花蛙贴图 ----------
Rep 'tray-icon' @'
    // 32×32 tray icon: white six-armed snowflake on a blue circle (straight alpha, as icons expect)
    public static void TrayIcon(uint* buf, int n)
    {
        float c = n / 2f;
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                float px = x + 0.5f - c, py = y + 0.5f - c;
                float r = MathF.Sqrt(px * px + py * py);
                float bgA = Math.Clamp(c - 0.5f - r, 0, 1);
                float dist = 99;
                for (int k = 0; k < 6; k++)
                {
                    float ang = k * MathF.PI / 3, ex = MathF.Cos(ang), ey = MathF.Sin(ang);
                    float tt = Math.Clamp(px * ex + py * ey, 0, c * 0.72f);
                    float qx = px - ex * tt, qy = py - ey * tt;
                    dist = MathF.Min(dist, MathF.Sqrt(qx * qx + qy * qy));
                }
                float flake = Math.Clamp(1.7f - dist, 0, 1) * bgA;
                float rr = 0.25f + 0.75f * flake, gg = 0.47f + 0.53f * flake, bb = 0.85f + 0.15f * flake;
                uint a = (uint)(bgA * 255);
                buf[y * n + x] = (a << 24) | ((uint)(rr * 255) << 16) | ((uint)(gg * 255) << 8) | (uint)(bb * 255);
            }
    }
'@ @'
    // 托盘图标：直接用小号的黄色雪花蛙贴图（图标要的是非预乘 alpha，这里还原回去）
    public static void TrayIcon(uint* buf, int n)
    {
        var sp = n <= 20 ? Sprites.IconSmall : Sprites.Icon;
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                int sx = Math.Min(sp.N - 1, x * sp.N / n), sy = Math.Min(sp.N - 1, y * sp.N / n);
                int i = (sy * sp.N + sx) * 4;
                uint a = sp.Px[i + 3];
                uint bb = 0, gg = 0, rr = 0;
                if (a > 0)
                {
                    rr = (uint)MathF.Min(255, sp.Px[i + 2] * 255f / a);
                    gg = (uint)MathF.Min(255, sp.Px[i + 1] * 255f / a);
                    bb = (uint)MathF.Min(255, sp.Px[i] * 255f / a);
                }
                buf[y * n + x] = (a << 24) | (rr << 16) | (gg << 8) | bb;
            }
    }
'@

# ---------- 10. 文案 / 标题 / 配置路径 ----------
Rep 'wnd-title' '"WinterIsComingWnd", "WinterIsComing", WS_POPUP' '"NaiwaIsComingWnd", "奶蛙来了", WS_POPUP'
Rep 'tray-title' '"WinterIsComingWnd", "WinterIsComing tray", WS_POPUP' '"NaiwaIsComingWnd", "奶蛙来了 tray", WS_POPUP'
Rep 'wndclass' '"WinterIsComingWnd"' '"NaiwaIsComingWnd"'
Rep 'cfg-path' '"WinterIsComing", "settings.txt")' '"NaiwaIsComing", "settings.txt")'
Rep 'tip' 'szTip = "WinterIsComing ❄"' 'szTip = "奶蛙来了 ❄"'

Rep 'guide' @'
        const string text =
            "It's snowing on your desktop! Here's what you can do:\n\n" +
            "•  Roll a snowball: slide your mouse sideways over snow\n" +
            "•  Push it: roll one snowball into another\n" +
            "•  Carry it: hold the left mouse button on a snowball and drag\n" +
            "•  Build a snowman: stack three snowballs\n" +
            "•  Make snow fly: drag a window\n" +
            "•  Hang fairy lights: tray icon → Fairy lights\n\n" +
            "Find everything under the ❄ icon in the system tray (bottom right; click ^ if you don't see it).";
        MessageBoxW(IntPtr.Zero, text, "Welcome to WinterIsComing ❄", MB_OK | MB_ICONINFORMATION | MB_SETFOREGROUND | MB_TOPMOST);
'@ @'
        const string text =
            "奶蛙开始往桌面上掉了！你可以这么玩：\n\n" +
            "•  滚奶蛙：鼠标在奶蛙堆上左右滑动\n" +
            "•  推一推：把一只滚到另一只身上\n" +
            "•  抱起来：按住鼠标左键拖动\n" +
            "•  叠三只：变成一只围红围巾的大奶蛙\n" +
            "•  抖一抖：拖动窗口，堆上的奶蛙会滑落\n" +
            "•  挂彩灯：托盘图标 → 彩灯 ✨\n\n" +
            "所有开关都在右下角托盘的雪花蛙图标里（看不到就点任务栏的 ^ 展开）。";
        MessageBoxW(IntPtr.Zero, text, "欢迎来到 奶蛙来了 ❄", MB_OK | MB_ICONINFORMATION | MB_SETFOREGROUND | MB_TOPMOST);
'@

Rep 'menu-pause' '"Resume snow" : "Pause snow"' '"继续奶蛙雨" : "暂停奶蛙雨"'
Rep 'menu-amount' '"Snow amount"' '"奶蛙量"'
Rep 'menu-light' '"Light"' '"少"'
Rep 'menu-medium' '"Medium"' '"中"'
Rep 'menu-heavy' '"Heavy"' '"多"'
Rep 'menu-lights' '"Fairy lights ✨"' '"彩灯 ✨"'
Rep 'menu-clear' '"Clear snow"' '"清空奶蛙"'
Rep 'menu-guide' '"How to play"' '"怎么玩"'
Rep 'menu-quit' '"Quit"' '"退出"'

if ($script:fail.Count -gt 0) {
    Write-Host "未匹配的替换点："
    foreach ($f in $script:fail) { Write-Host "  - $f" }
    exit 1
}

[IO.File]::WriteAllText($path, $script:src.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
Write-Host "Program.cs 已改写，$([math]::Round((Get-Item $path).Length/1KB,1)) KB"
