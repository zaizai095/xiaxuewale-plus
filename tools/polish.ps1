$ErrorActionPreference = 'Stop'
$real = 'D:\naiwa_is_coming\windows\Program.cs'
$src = [IO.File]::ReadAllText($real, [Text.UTF8Encoding]::new($false)).Replace("`r`n", "`n")
$fail = @()

function Rep([string]$tag, [string]$old, [string]$new) {
    if (-not $script:src.Contains($old)) { $script:fail += $tag; return }
    $script:src = $script:src.Replace($old, $new)
}

# 1. 身体颜色更饱和一点
Rep 'ball-color' `
"                Blend(row + x, cov, 0.91f + 0.09f * lit, 0.76f + 0.16f * lit, 0.33f + 0.33f * lit);" `
"                Blend(row + x, cov, 0.95f + 0.05f * lit, 0.73f + 0.18f * lit, 0.27f + 0.34f * lit);"

# 2. 奶蛙堆更明显的奶黄
Rep 'pile-color' `
"                Blend(buf + (long)y * bw + px, 0.97f * cov, 1.00f - 0.07f * kk, 0.96f - 0.16f * kk, 0.76f - 0.40f * kk);" `
"                Blend(buf + (long)y * bw + px, 0.97f * cov, 1.00f - 0.06f * kk, 0.94f - 0.20f * kk, 0.68f - 0.38f * kk);"

# 3. 头部：奶油色更淡、位置更低
Rep 'head-belly' `
"        // 脸颊/下巴的奶油色
        Ellipse(buf, bw, bh, cx, cy + R * 0.42f, R * 0.52f, R * 0.36f, Cfg.Belly.r, Cfg.Belly.g, Cfg.Belly.b, 0.80f);" `
"        // 脸颊/下巴的奶油色
        Ellipse(buf, bw, bh, cx, cy + R * 0.50f, R * 0.46f, R * 0.32f, Cfg.Belly.r, Cfg.Belly.g, Cfg.Belly.b, 0.45f);"

# 4. 笑脸：细密取点，避免一格一格的"牙齿"感
Rep 'head-smile' `
"        // 微笑
        for (int k = 0; k < 7; k++)
        {
            float t = k / 6f, a = MathF.PI * (1.15f + 0.70f * t);
            Circle(buf, bw, bh, cx + MathF.Cos(a) * R * 0.36f, cy - MathF.Sin(a) * R * 0.16f + R * 0.34f,
                   MathF.Max(0.7f * s, R * 0.05f), 0.35f, 0.22f, 0.10f, 0.85f);
        }" `
"        // 微笑（细密取点，连成一条顺滑的弧）
        for (int k = 0; k <= 22; k++)
        {
            float t = k / 22f, a = MathF.PI * (1.18f + 0.64f * t);
            Circle(buf, bw, bh, cx + MathF.Cos(a) * R * 0.38f, cy - MathF.Sin(a) * R * 0.13f + R * 0.30f,
                   MathF.Max(0.55f * s, R * 0.034f), 0.32f, 0.20f, 0.09f, 0.9f);
        }"

# 5. 围巾：围一圈 + 侧边垂坠 + 打结处
Rep 'head-scarf' `
"        // 红围巾：围一圈 + 垂下的一截
        RoundRect(buf, bw, bh, cx, cy + R * 0.88f, R * 0.92f, R * 0.15f, R * 0.12f, 0, cx, cy, 0.82f, 0.16f, 0.18f);
        RoundRect(buf, bw, bh, cx + R * 0.50f, cy + R * 1.24f, R * 0.14f, R * 0.34f, R * 0.08f, 0.15f, cx, cy, 0.82f, 0.16f, 0.18f);" `
"        // 红围巾：脖子上围一圈、侧面打个结、再垂下短短一截
        RoundRect(buf, bw, bh, cx, cy + R * 0.86f, R * 0.95f, R * 0.13f, R * 0.11f, 0, cx, cy, 0.84f, 0.16f, 0.18f);
        RoundRect(buf, bw, bh, cx + R * 0.62f, cy + R * 1.07f, R * 0.10f, R * 0.25f, R * 0.05f, MathF.PI * 0.42f, cx, cy, 0.80f, 0.14f, 0.16f);
        RoundRect(buf, bw, bh, cx + R * 0.60f, cy + R * 0.84f, R * 0.15f, R * 0.12f, R * 0.08f, 0, cx, cy, 0.84f, 0.16f, 0.18f);"

if ($fail.Count -gt 0) { Write-Host "未匹配: $($fail -join ', ')"; exit 1 }
[IO.File]::WriteAllText($real, $src.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
Write-Host '精修完成'

# ---- 重建正式版 ----
$env:DOTNET_CLI_TELEMETRY_OPTOUT='1'; $env:DOTNET_NOLOGO='1'; $env:DOTNET_CLI_UI_LANGUAGE='en'
Get-Process NaiwaIsComing -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 800
Push-Location 'D:\naiwa_is_coming\windows'
& 'D:\dotnet\dotnet.exe' publish WinterIsComing.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o 'D:\naiwa_is_coming\out' 2>&1 | Select-Object -Last 3
Pop-Location

# ---- 重建带测试钩子的验证版 ----
Remove-Item 'D:\naiwa_verify\windows' -Recurse -Force -ErrorAction SilentlyContinue
robocopy 'D:\naiwa_is_coming\windows' 'D:\naiwa_verify\windows' /E /NFL /NDL /NJH /NJS /NP | Out-Null
$vp = 'D:\naiwa_verify\windows\Program.cs'
$t = [IO.File]::ReadAllText($vp)
$t = $t.Replace(
'        Render.World((uint*)bits, bw, bh, world, scale);',
@'
        Render.World((uint*)bits, bw, bh, world, scale);
        if (Environment.GetEnvironmentVariable("NAIWA_TEST_SNOWMAN") == "1")
        {
            if (testStack == null)
                testStack = new[]
                {
                    new Snowball { R = 56, X = 260, Y = 560, Decor = 0 },
                    new Snowball { R = 40, X = 260, Y = 560 - 56 - 40 + 8, Decor = 2 },
                    new Snowball { R = 30, X = 260, Y = 560 - 56 - 40 - 30 + 16, Decor = 1 },
                };
            foreach (var tb in testStack) Render.Ball((uint*)bits, bw, bh, tb, scale);
        }
'@)
$t = $t.Replace('    static readonly List<Win> found = new();', "    static Snowball[] testStack;`r`n    static readonly List<Win> found = new();")
[IO.File]::WriteAllText($vp, $t, (New-Object System.Text.UTF8Encoding($true)))
Push-Location 'D:\naiwa_verify\windows'
& 'D:\dotnet\dotnet.exe' publish WinterIsComing.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o 'D:\naiwa_verify\out' 2>&1 | Select-Object -Last 3
Pop-Location
Write-Host "两个版本都编译完成 (exit=$LASTEXITCODE)"
