# buka.ps1 <berkas exe> <map foto> : membuka gamenya di Windows, memencet beberapa tombol, memotret layar, dan memastikan gamenya masih hidup.
param([string]$Exe, [string]$Foto)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Foto | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type 'using System; using System.Runtime.InteropServices; public class Tuts { [DllImport("user32.dll")] public static extern void keybd_event(byte v, byte s, uint f, UIntPtr x); [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint c, uint t); }'
function Tekan([byte]$v, [int]$ms = 90) { $s = [byte][Tuts]::MapVirtualKey($v, 0); [Tuts]::keybd_event($v, $s, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds $ms; [Tuts]::keybd_event($v, $s, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 700 }
function Potret([string]$n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $g = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  [System.Drawing.Graphics]::FromImage($g).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $g.Save((Join-Path (Resolve-Path $Foto) "$n.png"))
}
$p = Start-Process -FilePath (Resolve-Path $Exe) -PassThru
Start-Sleep 45; Potret '1-buka'
Tekan 0x28; Potret '2-panah'          # panah bawah
Tekan 0x0D; Start-Sleep 6; Potret '3-enter'
Tekan 0x1B; Start-Sleep 4; Potret '4-esc'
# masuk ke laga: Enter terus sampai kick-off
foreach ($i in 5..9) { Tekan 0x0D; Start-Sleep 9; Potret "$i-enter" }
Tekan 0x44 2500; Tekan 0x4B; Potret '10-laga'      # lari ke kanan, lalu oper
$hidup = -not $p.HasExited
$log = Get-ChildItem "$env:APPDATA/Godot/app_userdata/FUTSAL 27/logs" -Filter *.log -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
if ($log) {
  Copy-Item $log.FullName "$Foto/log.txt"; Get-Content $log.FullName -TotalCount 40
  Select-String -Path $log.FullName -Pattern 'Vulkan|D3D12|OpenGL|ERROR|SCRIPT' | Select-Object -First 8 | ForEach-Object { "::notice title=log::$($_.Line)" }
}
if ($hidup) { "::notice title=RAM::{0:N0} MB" -f ((Get-Process -Id $p.Id).WorkingSet64 / 1MB); Stop-Process -Id $p.Id } else { Write-Error "Gamenya menutup sendiri, kode $($p.ExitCode)" }
