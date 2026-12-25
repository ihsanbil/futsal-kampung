# kirim.ps1 <map foto> : menaruh foto sebagai objek git lepas (tidak masuk cabang mana pun) supaya bisa dibaca lewat API GitHub.
param([string]$Foto)
Add-Type -AssemblyName System.Drawing
$jpg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
$mutu = New-Object System.Drawing.Imaging.EncoderParameters 1
$mutu.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]80)
$daftar = foreach ($f in Get-ChildItem $Foto -Filter *.png) {
  $g = [System.Drawing.Image]::FromFile($f.FullName); $m = New-Object System.IO.MemoryStream
  $g.Save($m, $jpg, $mutu)
  @{ encoding = 'base64'; content = [Convert]::ToBase64String($m.ToArray()) } | ConvertTo-Json | Set-Content kirim.json
  "$($f.BaseName)=$(gh api "repos/$env:GITHUB_REPOSITORY/git/blobs" --input kirim.json --jq .sha)"
}
"::notice title=foto::$($daftar -join ' ')"
