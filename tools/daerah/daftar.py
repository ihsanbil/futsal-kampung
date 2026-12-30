#!/usr/bin/env python3
"""daftar.py SIMPANAN keluar.txt : nama provinsi, kabupaten, dan kecamatan untuk kotak cari di dalam game.
Satu baris satu nama: kode|nama. Kode pendek berarti provinsi, lalu kabupaten, lalu kecamatan."""
import sys, zlib
from wilayah import desa

baris, sudah = [], set()
for k, v in sorted(desa(sys.argv[1]).items()):
    for kode, nama in ((k[:2], v[0]['province']), (k[:5], v[0]['city']), (k, v[0]['district'])):
        if kode not in sudah: sudah.add(kode); baris.append(f'{kode}|{nama}')
b = '\n'.join(baris).encode()
open(sys.argv[2], 'wb').write(len(b).to_bytes(4, 'little') + zlib.compress(b, 9)); print(len(baris), 'nama', len(b), 'byte')
