$ErrorActionPreference = 'Stop'
$real = 'D:\naiwa_is_coming\windows'
$ver  = 'D:\naiwa_verify_tmp'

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
                var a = new Snowball { R = 28, X = 300, Y = 640, Decor = 0 };
                var b = new Snowball { R = 20, X = 300, Y = a.Y - a.R - 20 + 3, Below = a, Decor = 2 };
                var c = new Snowball { R = 15, X = 300, Y = b.Y - b.R - 15 + 3, Below = b, Decor = 1 };
                var d1 = new Snowball { R = 7, X = 560, Y = 640, Decor = 0 };
                var d2 = new Snowball { R = 14, X = 660, Y = 640, Decor = 0 };
                var d3 = new Snowball { R = 24, X = 780, Y = 640, Decor = 0 };
                testStack = new[] { a, b, c, d1, d2, d3 };
            }
            foreach (var tb in testStack)
                if (tb.Decor == 0) Render.Ball((uint*)bits, bw, bh, tb, scale);
            Render.TestSnowman((uint*)bits, bw, bh, testStack[2], scale);
        }
'@
$t = $t.Replace('        Render.World((uint*)bits, bw, bh, world, scale);', $inject)
$t = $t.Replace('    static readonly List<Win> found = new();', "    static Snowball[] testStack;`r`n    static readonly List<Win> found = new();")
# 把 Snowman 暴露出来给测试用
$t = $t.Replace('    static void Snowman(uint* buf, int bw, int bh, Snowball head, float s)', '    public static void TestSnowman(uint* buf, int bw, int bh, Snowball head, float s) => Snowman(buf, bw, bh, head, s);' + "`r`n" + '    static void Snowman(uint* buf, int bw, int bh, Snowball head, float s)')
[IO.File]::WriteAllText($vp, $t.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding($true)))

$env:DOTNET_CLI_TELEMETRY_OPTOUT='1'; $env:DOTNET_NOLOGO='1'; $env:DOTNET_CLI_UI_LANGUAGE='en'
Push-Location "$ver\windows"
& 'D:\dotnet\dotnet.exe' publish WinterIsComing.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o "$ver\out" 2>&1 | Select-Object -Last 2
Pop-Location
if ($LASTEXITCODE -ne 0) { Write-Host '验证版编译失败'; exit 1 }

$env:NAIWA_TEST_SNOWMAN='1'
Start-Process -FilePath "$ver\out\NaiwaIsComing.exe" -WorkingDirectory "$ver\out"
Start-Sleep -Seconds 5

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$b=[System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp=New-Object System.Drawing.Bitmap($b.Width,$b.Height)
$g=[System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen(0,0,0,0,$bmp.Size); $g.Dispose()
$r=New-Object System.Drawing.Rectangle(220,560,760,340)
$c=$bmp.Clone($r,$bmp.PixelFormat)
$d=New-Object System.Drawing.Bitmap(($r.Width*2),($r.Height*2))
$gg=[System.Drawing.Graphics]::FromImage($d)
$gg.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gg.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gg.DrawImage($c,0,0,$d.Width,$d.Height)
$out='D:\naiwa_is_coming\tools\效果_贴图球与雪人.png'
$d.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$gg.Dispose(); $d.Dispose(); $c.Dispose(); $bmp.Dispose()

Start-Sleep -Milliseconds 300
Get-Process NaiwaIsComing -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$ver*" } | Stop-Process -Force
Start-Sleep -Milliseconds 500
Remove-Item $ver -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "已生成 $out"
