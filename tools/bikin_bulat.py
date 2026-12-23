"""Lembar lingkaran untuk tombol dan peta di laga: petak 0 penuh, sisanya cincin makin tebal (hud.gd CINCIN).
Jalankan: python3 tools/bikin_bulat.py"""
from PIL import Image
import math

N = 256
CINCIN = [0.02, 0.03, 0.045, 0.065, 0.095, 0.14, 0.2, 0.3]      # tebal dibanding jari-jari luar
im = Image.new("LA", (N * 3, N * 3), (255, 0))
px = im.load()
R = N / 2 - 4
for i in range(9):
    ox, oy = i % 3 * N, i // 3 * N
    dalam = R * (1 - CINCIN[i - 1]) if i else -9
    for y in range(N):
        for x in range(N):
            d = math.hypot(x + 0.5 - N / 2, y + 0.5 - N / 2)
            a = min(1, max(0, R - d + 0.5)) * min(1, max(0, d - dalam + 0.5))
            px[ox + x, oy + y] = (255, round(a * 255))
im.convert("RGBA").save("assets/bulat.png", optimize=True)
