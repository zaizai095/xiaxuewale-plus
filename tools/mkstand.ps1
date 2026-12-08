$ErrorActionPreference = 'Stop'
$real = 'D:\naiwa_is_coming\windows'
$ver  = 'D:\naiwa_verify_tmp'

Remove-Item $ver -Recurse -Force -ErrorAction SilentlyContinue
robocopy $real "$ver\windows" /E /NFL /NDL /NJH /NJS /NP | Out-Null
robocopy "D:\naiwa_is_coming\assets" "$ver\assets" /E /NFL /NDL /NJH /NJS /NP | Out-Null
$vp = "$ver\windows\Program.cs"
$t = [IO.File]::ReadAllText($vp).Replace("`r`n", "`n")

$afterWorld = @'
        if (Environment.GetEnvironmentVariable("NAIWA_TEST_STAND") == "1")
        {
            world.Ground.TopY = bh / scale - 4;
            world.FillTaskbar(Cfg.StandSquare);
            System.IO.File.WriteAllText(@"D:\naiwa_is_coming\tools\stand_debug.txt",
                string.Format("n={0} W={1} topY={2} base={3} hidden={4}\n",
                    world.Standings.Count, world.W, world.Ground.TopY, world.Standings[0].BaseY, world.Standings[0].Hidden));
        }
'@
$t = $t.Replace('        if (Setting("fillTaskbar")) world.FillTaskbar(Cfg.StandSquare);', '        if (Setting("fillTaskbar")) world.FillTaskbar(Cfg.StandSquare);' + "`n" + $afterWorld)

$afterRender = @'
        Render.World((uint*)bits, bw, bh, world, scale);
        if (Environment.GetEnvironmentVariable("NAIWA_TEST_STAND") == "1" && (tickN++ % 120) == 0)
        {
            var sb = new System.Text.StringBuilder();
            sb.AppendFormat("tick W={0} H={1} groundTop={2} taskbar={3} n={4}\n", world.W, world.H, world.Ground.TopY, world.GroundIsTaskbar, world.Standings.Count);
            for (int i = 0; i < System.Math.Min(3, world.Standings.Count); i++)
            {
                var s0 = world.Standings[i];
                sb.AppendFormat("  #{0} X={1} base={2} h={3} hidden={4} occ0={5}\n", i, s0.X, s0.BaseY, s0.H, s0.Hidden, s0.Pile.Occ[s0.Pile.Col(s0.X)]);
            }
            System.IO.File.AppendAllText(@"D:\naiwa_is_coming\tools\stand_debug.txt", sb.ToString());
        }
'@
$t = $t.Replace('        Render.World((uint*)bits, bw, bh, world, scale);', $afterRender.TrimEnd())
$t = $t.Replace('    static readonly List<Win> found = new();', "    static int tickN;`n    static readonly List<Win> found = new();")

[IO.File]::WriteAllText($vp, $t.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))

$env:DOTNET_CLI_TELEMETRY_OPTOUT='1'; $env:DOTNET_NOLOGO='1'; $env:DOTNET_CLI_UI_LANGUAGE='en'
Push-Location "$ver\windows"
& 'D:\dotnet\dotnet.exe' publish WinterIsComing.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o "$ver\out" 2>&1 | Select-Object -Last 3
Pop-Location
if ($LASTEXITCODE -ne 0) { Write-Host '验证版编译失败'; exit 1 }

Remove-Item 'D:\naiwa_is_coming\tools\stand_debug.txt' -ErrorAction SilentlyContinue
$env:NAIWA_TEST_STAND='1'
Start-Process -FilePath (Join-Path "$ver\out" '下雪蛙了_测试版.exe') -WorkingDirectory "$ver\out"
Start-Sleep -Seconds 6

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$b=[System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
$g=[System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen(0,0,0,0,$bmp.Size); $g.Dispose()
$r=New-Object System.Drawing.Rectangle(0,($b.Height-260),1200,260)
$c=$bmp.Clone($r,$bmp.PixelFormat)
$c.Save('D:\naiwa_is_coming\tools\效果_站立奶蛙.jpg',[System.Drawing.Imaging.ImageFormat]::Jpeg)
$c.Dispose(); $bmp.Dispose()

Get-Process -Name '下雪蛙了_测试版' -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$ver*" } | Stop-Process -Force
Start-Sleep -Milliseconds 500
Write-Host '--- debug ---'
Get-Content 'D:\naiwa_is_coming\tools\stand_debug.txt' -TotalCount 12