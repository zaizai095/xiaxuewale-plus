$ErrorActionPreference = 'Stop'
$real = 'D:\naiwa_is_coming\windows'
$ver  = 'D:\naiwa_verify_tmp'

# 复制源码并注入"直接绘制三球"的测试钩子
Remove-Item $ver -Recurse -Force -ErrorAction SilentlyContinue
robocopy $real "$ver\windows" /E /NFL /NDL /NJH /NJS /NP | Out-Null
$vp = "$ver\windows\Program.cs"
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
Push-Location "$ver\windows"
& 'D:\dotnet\dotnet.exe' publish WinterIsComing.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o "$ver\out" 2>&1 | Select-Object -Last 1
Pop-Location

$env:NAIWA_TEST_SNOWMAN='1'
Start-Process -FilePath "$ver\out\NaiwaIsComing.exe" -WorkingDirectory "$ver\out"
Start-Sleep -Seconds 5

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$b=[System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
$g=[System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen(0,0,0,0,$bmp.Size); $g.Dispose()
$r=New-Object System.Drawing.Rectangle(180,340,380,420)
$c=$bmp.Clone($r,$bmp.PixelFormat)
$d=New-Object System.Drawing.Bitmap(($r.Width*2),($r.Height*2))
$gg=[System.Drawing.Graphics]::FromImage($d)
$gg.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gg.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gg.DrawImage($c,0,0,$d.Width,$d.Height)
$out = 'D:\naiwa_is_coming\tools\效果_三球大奶蛙.png'
$d.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$gg.Dispose(); $d.Dispose(); $c.Dispose(); $bmp.Dispose()

Get-Process NaiwaIsComing -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$ver*" } | Stop-Process -Force
Start-Sleep -Milliseconds 500
Remove-Item $ver -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "已生成 $out ；临时验证目录已删除"
