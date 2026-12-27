<#
banners 폴더의 그림을 월드가 받는 2048 정사각 시트 한 장으로 합친다. Windows PowerShell 5.1에서 실행한다.
위에서부터 01~06, header, 제어 줄이고 한 줄은 2048x256이다. 파일이 없는 줄은 제어 줄에 검은색을 남겨 월드에서 현수막을 떼어 낸다.
#>
param([string]$From = "$PSScriptRoot\banners", [string]$To = "$PSScriptRoot\site")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$wide = 2048; $tall = 256
$names = '01', '02', '03', '04', '05', '06', 'header'

$sheet = New-Object Drawing.Bitmap $wide, $wide, ([Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [Drawing.Graphics]::FromImage($sheet)
$g.Clear([Drawing.Color]::White)
$g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
$edge = New-Object Drawing.Imaging.ImageAttributes
$edge.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)

for ($i = 0; $i -lt $names.Count; $i++) {
    $file = Get-ChildItem -LiteralPath $From -File | Where-Object { $_.BaseName -eq $names[$i] -and $_.Extension -match '^\.(png|jpe?g)$' } | Select-Object -First 1
    if (-not $file) {
        Write-Host "$($names[$i]): 파일 없음"
        if ($i -lt 6) { $g.FillRectangle([Drawing.Brushes]::Black, $i * $tall, 7 * $tall, $tall, $tall) }
        continue
    }
    $art = New-Object Drawing.Bitmap $file.FullName
    $row = New-Object Drawing.Rectangle 0, ($i * $tall), $wide, $tall
    $g.SetClip($row)
    # 비율이 8:1에서 12% 안쪽이면 꽉 채우고, 더 다르면 자르지 않고 가운데에 넣은 뒤 귀퉁이 색으로 채운다.
    $ratio = $art.Width / $art.Height / ($wide / $tall)
    $box = $row; $note = ''
    if ([Math]::Abs($ratio - 1) -gt .12) {
        $w = [int][Math]::Round($wide * [Math]::Min(1.0, $ratio)); $h = [int][Math]::Round($tall * [Math]::Min(1.0, 1 / $ratio))
        $box = New-Object Drawing.Rectangle ([int](($wide - $w) / 2)), ($i * $tall + [int](($tall - $h) / 2)), $w, $h
        $note = ' 비율이 8:1이 아니라 남는 자리를 채웠습니다.'
    }
    # 바탕이 투명한 그림은 흰 천에 인쇄한 것으로 본다.
    $corner = $art.GetPixel(0, 0)
    if ($corner.A -lt 128) { $corner = [Drawing.Color]::White }
    $fill = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, $corner))
    $g.FillRectangle($fill, $row)
    $g.DrawImage($art, $box, 0, 0, $art.Width, $art.Height, [Drawing.GraphicsUnit]::Pixel, $edge)
    $g.ResetClip()
    Write-Host "$($names[$i]): $($file.Name) $($art.Width)x$($art.Height)$note"
    $fill.Dispose(); $art.Dispose()
}
$g.Dispose()
[void](New-Item -ItemType Directory -Force $To)
$out = Join-Path (Resolve-Path -LiteralPath $To) 'sheet.png'
$sheet.Save($out, [Drawing.Imaging.ImageFormat]::Png); $sheet.Dispose()
Set-Content -LiteralPath (Join-Path $To 'index.html') -Encoding utf8 -Value '<!doctype html><meta charset="utf-8"><title>현수막 시트</title><img src="sheet.png" style="width:100%;max-width:2048px">'
Write-Host "sheet.png $([Math]::Round((Get-Item -LiteralPath $out).Length / 1MB, 2)) MB"
python "$PSScriptRoot/links.py" $From $To "$PSScriptRoot/links.json"
if ($LASTEXITCODE -ne 0) { throw "QR generation failed" }
