#!/usr/bin/env python3
"""kabupaten.py : buat paket semua kecamatan satu kabupaten.

    python kabupaten.py 32.15 KERJA KELUAR [kecamatan,...]

KELUAR/32.15.16.f27 dan seterusnya, satu berkas per kecamatan; KELUAR/32.15.json daftarnya: {kode: [panjang, sidik sha256 16 huruf, jumlah rumah]}.
Sesudah itu jalankan satukan.py, lalu salin berkas .f27 dan paket.bin ke web/daerah/ ."""
import concurrent.futures as cf, hashlib, json, os, subprocess, sys, time, zlib
import pyarrow.parquet as pq
import ambil_data as ad
from wilayah import desa, kotak

KAB, KERJA, KELUAR = sys.argv[1:4]
pilih = set(sys.argv[4].split(',')) if len(sys.argv) > 4 else None
semua = desa(KERJA); kec = {k: v for k, v in semua.items() if k.startswith(KAB + '.') and (not pilih or k in pilih)}
letak = {k: kotak(v) for k, v in kec.items()}; kosong = [k for k, b in letak.items() if not b]; letak = {k: b for k, b in letak.items() if b}
titik = [(r['village'], r['latitude'], r['longitude']) for v in semua.values() for r in v if r.get('latitude')]
t0 = time.time(); data = f'{KERJA}/{KAB}'; os.makedirs(data, exist_ok=True); os.makedirs(KELUAR, exist_ok=True)
# kabupaten yang luas diambil bertahap: kotak kecamatannya digabung selama kosongnya tidak banyak
tabel = {j: ad.ambil(KERJA, j, min(b[0] for b in letak.values()), min(b[1] for b in letak.values()), max(b[2] for b in letak.values()), max(b[3] for b in letak.values())) for j in ad.JENIS}
print(KAB, len(letak), 'kecamatan,', {j: t.num_rows for j, t in tabel.items()}, f'{time.time() - t0:.0f} detik', flush=True)

def satu(k):
    b = letak[k]; d = f'{data}/{k}'; os.makedirs(d, exist_ok=True); r = kec[k][0]
    for j, t in tabel.items(): pq.write_table(ad.di_kotak(t, *b), f'{d}/{j}.parquet')
    json.dump([p for p in titik if b[0] < p[2] < b[2] and b[1] < p[1] < b[3]], open(f'{d}/desa.json', 'w'))
    p = subprocess.run([sys.executable, '-I', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bikin_paket.py'), d, r['district'], r['city'], f'{d}/{k}.f27', *map(str, b), f'{d}/desa.json'], capture_output=True, text=True, timeout=900)
    if p.returncode == 0: p = subprocess.run([sys.executable, '-I', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'minggir.py'), f'{d}/{k}.f27'], capture_output=True, text=True)
    print(k, r['district'], (p.stdout.strip().split('\n') or [''])[-1] if p.returncode == 0 else 'GAGAL: ' + p.stderr.strip().split('\n')[-1], flush=True)
    return k, p.returncode == 0
with cf.ThreadPoolExecutor(os.cpu_count() or 2) as t: hasil = dict(t.map(satu, letak))
daftar = {}
for k in sorted(k for k, ok in hasil.items() if ok):
    b = open(f'{data}/{k}/{k}.f27', 'rb').read(); n = json.loads(zlib.decompress(b[8:])[4:4 + int.from_bytes(zlib.decompress(b[8:])[:4], 'little')])['jumlah'][0]
    daftar[k] = [len(b), hashlib.sha256(b).hexdigest()[:16], n]; open(f'{KELUAR}/{k}.f27', 'wb').write(b)
json.dump(daftar, open(f'{KELUAR}/{KAB}.json', 'w'), separators=(',', ':'))
gagal = kosong + [k for k, ok in hasil.items() if not ok]
print(f'{KAB}: {len(daftar)} paket, {sum(v[0] for v in daftar.values()) / 2**20:.1f} MB, {time.time() - t0:.0f} detik' + (f', gagal {gagal}' if gagal else ''))
