#!/usr/bin/env python3
"""satukan.py KELUAR : gabungkan semua KELUAR/*.json jadi KELUAR/paket.bin, daftar paket yang sudah tersedia untuk game."""
import glob, json, os, sys, zlib

isi = {os.path.basename(p)[:-5]: json.load(open(p)) for p in sorted(glob.glob(f'{sys.argv[1]}/*.json'))}
b = json.dumps({'versi': 1, 'paket': isi}, separators=(',', ':')).encode()
open(f'{sys.argv[1]}/paket.bin', 'wb').write(len(b).to_bytes(4, 'little') + zlib.compress(b, 9)); print(len(isi), 'kabupaten,', sum(map(len, isi.values())), 'kecamatan')
