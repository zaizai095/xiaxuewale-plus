Add-Type -AssemblyName System.Drawing
$srcs = @{
  ball = 'C:\Users\Administrator\AppData\Local\Doubao\User Data\ClipboardTemp\a56cb60c-54f9-4ef8-a141-8747934a8e7a.png'
  snow = 'C:\Users\Administrator\AppData\Local\Doubao\User Data\ClipboardTemp\47f2097f-4524-455b-ba82-4aa42ec71fed.png'
}
foreach ($k in $srcs.Keys) {
  $bmp = [System.Drawing.Bitmap]::FromFile($srcs[$k])
  $w = $bmp.Width; $h = $bmp.Height
  Write-Output "== $k ${w}x${h}"
  $hist = @{}
  for ($y = [int]($h*0.8); $y -lt $h; $y += 3) {
    for ($x = 0; $x -lt $w; $x += 3) {
      $c = $bmp.GetPixel($x,$y)
      $mx = [Math]::Max($c.R,[Math]::Max($c.G,$c.B)); $mn = [Math]::Min($c.R,[Math]::Min($c.G,$c.B))
      if ($mx -ge 150) { $b = [int](($mx-$mn)/10)*10; if(-not $hist.ContainsKey($b)){$hist[$b]=0}; $hist[$b]++ }
    }
  }
  $hist.GetEnumerator() | Sort-Object Name | Select-Object -First 12 | ForEach-Object { Write-Output ("   sat {0}-{1}: {2}" -f $_.Name, ([int]$_.Name+9), $_.Value) }
  foreach ($yy in @([int]($h*0.9), [int]($h*0.985))) {
    $row = @()
    for ($x = [int]($w*0.42); $x -lt [int]($w*0.62); $x += 24) {
      $c = $bmp.GetPixel($x,$yy)
      $row += ("{0}:({1},{2},{3})" -f $x,$c.R,$c.G,$c.B)
    }
    Write-Output ("   y=$yy " + ($row -join ' '))
  }
  $bmp.Dispose()
}
