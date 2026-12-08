$ErrorActionPreference = 'Stop'
$real = 'D:\naiwa_is_coming\windows'
$ver  = 'D:\naiwa_verify_tmp'

Remove-Item $ver -Recurse -Force -ErrorAction SilentlyContinue
robocopy $real "$ver\windows" /E /NFL /NDL /NJH /NJS /NP | Out-Null
robocopy "D:\naiwa_is_coming\assets" "$ver\assets" /E /NFL /NDL /NJH /NJS /NP | Out-Null
$vp = "$ver\windows\Program.cs"
$t = [IO.File]::ReadAllText($vp).Replace("`r`n", "`n")

# 测试入口：造三只叠好的球，走 MouseUp 里那条「三球成雪人」的同一段逻辑
$testMethod = @'
    public void TestForm()
    {
        var a = new Snowball { R = 28, X = 420, Y = Ground.TopY - 28 + 2, Pile = Ground };
        var b = new Snowball { R = 22, X = 420, Y = a.Y - a.R - 22 * 0.82f, Below = a };
        var c = new Snowball { R = 16, X = 420, Y = b.Y - b.R - 16 * 0.82f, Below = b };
        Balls.Add(a); Balls.Add(b); Balls.Add(c);
        FormSnowman(Stack(a));
    }

    /// 一键铺满
'@
$t = $t.Replace('    /// 一键铺满', $testMethod)

$hook = @'
        if (Environment.GetEnvironmentVariable("NAIWA_TEST_FORM") == "1")
        {
            world.Ground.TopY = bh / scale - 4;
            world.TestForm();
            System.IO.File.WriteAllText(@"D:\naiwa_is_coming\tools\form_debug.txt",
                string.Format("balls={0} standings={1} h={2} base={3}\n", world.Balls.Count, world.Standings.Count,
                    world.Standings.Count > 0 ? world.Standings[0].H : 0, world.Standings.Count > 0 ? world.Standings[0].BaseY : 0));
        }
'@
$t = $t.Replace('        if (Setting("fillTaskbar")) world.FillTaskbar(Cfg.StandSquare);', '        if (Setting("fillTaskbar")) world.FillTaskbar(Cfg.StandSquare);' + "`n" + $hook)

[IO.File]::WriteAllText($vp, $t.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))

$env:DOTNET_CLI_TELEMETRY_OPTOUT='1'; $env:DOTNET_NOLOGO='1'; $env:DOTNET_CLI_UI_LANGUAGE='en'
Push-Location "$ver\windows"
& 'D:\dotnet\dotnet.exe' publish WinterIsComing.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o "$ver\out" 2>&1 | Select-Object -Last 2
Pop-Location
if ($LASTEXITCODE -ne 0) { Write-Host '验证版编译失败'; exit 1 }

$env:NAIWA_TEST_FORM='1'
Start-Process -FilePath (Join-Path "$ver\out" '下雪蛙了_测试版.exe') -WorkingDirectory "$ver\out"
Start-Sleep -Seconds 6

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$b=[System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
$g=[System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen(0,0,0,0,$bmp.Size); $g.Dispose()
$r=New-Object System.Drawing.Rectangle(300,($b.Height-330),460,330)
$c=$bmp.Clone($r,$bmp.PixelFormat)
$c.Save('D:\naiwa_is_coming\tools\效果_三球成永久奶蛙.jpg',[System.Drawing.Imaging.ImageFormat]::Jpeg)
$c.Dispose(); $bmp.Dispose()

Get-Process -Name '下雪蛙了_测试版' -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$ver*" } | Stop-Process -Force
Start-Sleep -Milliseconds 400
Get-Content 'D:\naiwa_is_coming\tools\form_debug.txt'