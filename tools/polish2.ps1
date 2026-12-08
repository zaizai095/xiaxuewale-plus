$ErrorActionPreference = 'Stop'
$real = 'D:\naiwa_is_coming\windows\Program.cs'
$src = [IO.File]::ReadAllText($real, [Text.UTF8Encoding]::new($false)).Replace("`r`n", "`n")
$fail = @()
function Rep([string]$tag, [string]$old, [string]$new) {
    if (-not $script:src.Contains($old)) { $script:fail += $tag; return }
    $script:src = $script:src.Replace($old, $new)
}

# 身体更深一点的奶黄
Rep 'ball-color' `
"                Blend(row + x, cov, 0.95f + 0.05f * lit, 0.73f + 0.18f * lit, 0.27f + 0.34f * lit);" `
"                Blend(row + x, cov, 0.96f + 0.04f * lit, 0.70f + 0.17f * lit, 0.22f + 0.30f * lit);"

# 围巾垂坠改回竖直、短一些
Rep 'scarf-tail' `
"        RoundRect(buf, bw, bh, cx + R * 0.62f, cy + R * 1.07f, R * 0.10f, R * 0.25f, R * 0.05f, MathF.PI * 0.42f, cx, cy, 0.80f, 0.14f, 0.16f);" `
"        RoundRect(buf, bw, bh, cx + R * 0.58f, cy + R * 1.04f, R * 0.10f, R * 0.22f, R * 0.05f, 0.12f, cx, cy, 0.80f, 0.14f, 0.16f);"

if ($fail.Count -gt 0) { Write-Host "未匹配: $($fail -join ', ')"; exit 1 }
[IO.File]::WriteAllText($real, $src.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
Write-Host '第二轮精修完成'

# 验证版：修正三球间距，按真实堆叠几何摆放
Remove-Item 'D:\naiwa_verify\windows' -Recurse -Force -ErrorAction SilentlyContinue
robocopy 'D:\naiwa_is_coming\windows' 'D:\naiwa_verify\windows' /E /NFL /NDL /NJH /NJS /NP | Out-Null
$vp = 'D:\naiwa_verify\windows\Program.cs'
$t = [IO.File]::ReadAllText($vp).Replace("`r`n", "`n")
$inject = @'
        Render.World((uint*)bits, bw, bh, world, scale);
        if (Environment.GetEnvironmentVariable("NAIWA_TEST_SNOWMAN") == "1")
        {
            if (testStack == null)
            {
                var a = new Snowball { R = 56, X = 260, Y = 620, Decor = 0 };
                var b = new Snowball { R = 40, X = 260, Y = a.Y - a.R - 40 + 5, Decor = 2 };
                var c = new Snowball { R = 30, X = 260, Y = b.Y - b.R - 30 + 4, Decor = 1 };
                testStack = new[] { a, b, c };
            }
            foreach (var tb in testStack) Render.Ball((uint*)bits, bw, bh, tb, scale);
        }
'@
$t = $t.Replace('        Render.World((uint*)bits, bw, bh, world, scale);', $inject)
$t = $t.Replace('    static readonly List<Win> found = new();', "    static Snowball[] testStack;`r`n    static readonly List<Win> found = new();")
[IO.File]::WriteAllText($vp, $t.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))

$env:DOTNET_CLI_TELEMETRY_OPTOUT='1'; $env:DOTNET_NOLOGO='1'; $env:DOTNET_CLI_UI_LANGUAGE='en'
Get-Process NaiwaIsComing -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 800
Push-Location 'D:\naiwa_verify\windows'
& 'D:\dotnet\dotnet.exe' publish WinterIsComing.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o 'D:\naiwa_verify\out' 2>&1 | Select-Object -Last 2
Pop-Location
Write-Host "验证版编译完成 exit=$LASTEXITCODE"
