#!/usr/bin/env python3
"""ambil_data.py : ambil data Overture Maps untuk satu kotak wilayah, langsung dari berkas parquet umumnya.

    python ambil_data.py SIMPANAN KELUAR xmin ymin xmax ymax

SIMPANAN menampung kaki berkas (keterangan letak tiap kelompok baris), cukup diambil sekali untuk semua wilayah.
KELUAR diisi building, segment, water, land_use, place (.parquet) untuk bikin_paket.py.
Yang diunduh cuma kelompok baris yang menyentuh kotaknya, lewat potongan HTTP."""
import concurrent.futures as cf, io, json, os, re, sys
import pyarrow as pa, pyarrow.compute as pc, pyarrow.parquet as pq, requests

RILIS = '2026-12-16.0'
URL = 'https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com/'
JENIS = {'building': ('buildings', ['geometry']), 'segment': ('transportation', ['geometry', 'class', 'subtype', 'names']), 'water': ('base', ['geometry', 'class', 'subtype', 'names']),
         'land_use': ('base', ['geometry', 'subtype', 'class', 'names']), 'place': ('places', ['geometry', 'names', 'confidence'])}
sesi = requests.Session()
sesi.mount('https://', requests.adapters.HTTPAdapter(pool_maxsize=24, max_retries=requests.adapters.Retry(4, backoff_factor=1, status_forcelist=[500, 502, 503, 504])))

def daftar_berkas(jenis):
    awalan, hasil, lanjut = f'release/{RILIS}/theme={JENIS[jenis][0]}/type={jenis}/', [], ''
    while True:
        r = sesi.get(URL, params={'list-type': 2, 'prefix': awalan, **({'continuation-token': lanjut} if lanjut else {})}, timeout=60); r.raise_for_status()
        hasil += [(k, int(n)) for k, n in re.findall(r'<Key>([^<]+)</Key>.*?<Size>(\d+)</Size>', r.text, re.S)]
        m = re.search(r'<NextContinuationToken>([^<]+)<', r.text)
        if not m: return hasil
        lanjut = m[1]

class Jauh(io.RawIOBase):
    """Berkas di seberang internet yang dibaca sepotong-sepotong."""
    def __init__(s, k, n): s.k, s.n, s.p = k, n, 0
    def readable(s): return True
    def seekable(s): return True
    def tell(s): return s.p
    def seek(s, o, w=0): s.p = o if w == 0 else (s.p + o if w == 1 else s.n + o); return s.p
    def readinto(s, b):
        n = min(len(b), s.n - s.p)
        if n <= 0: return 0
        r = sesi.get(URL + s.k, headers={'Range': f'bytes={s.p}-{s.p + n - 1}'}, timeout=90); r.raise_for_status()
        b[:len(r.content)] = r.content; s.p += len(r.content); return len(r.content)

def kaki(simpanan, jenis):
    """[[berkas, ukuran, [[nomor kelompok, xmin, ymin, xmax, ymax], ...]], ...]"""
    p = f'{simpanan}/kaki_{RILIS}_{jenis}.json'
    if os.path.exists(p): return json.load(open(p))
    def satu(b):
        m = pq.ParquetFile(io.BufferedReader(Jauh(*b), 1 << 17)).metadata; kol = {m.schema.column(i).path: i for i in range(m.num_columns)}; h = []
        for g in range(m.num_row_groups):
            s = {q: m.row_group(g).column(kol['bbox.' + q]).statistics for q in ('xmin', 'ymin', 'xmax', 'ymax')}
            h.append([g, s['xmin'].min, s['ymin'].min, s['xmax'].max, s['ymax'].max])
        return [*b, h]
    with cf.ThreadPoolExecutor(16) as t: hasil = list(t.map(satu, daftar_berkas(jenis)))
    os.makedirs(simpanan, exist_ok=True); json.dump(hasil, open(p + '.baru', 'w')); os.replace(p + '.baru', p)
    return hasil

def di_kotak(t, x0, y0, x1, y1):
    b = t['bbox'].combine_chunks(); s = lambda p: pc.struct_field(b, p)
    return t.filter(pc.and_(pc.and_(pc.less_equal(s('xmin'), x1), pc.greater_equal(s('xmax'), x0)), pc.and_(pc.less_equal(s('ymin'), y1), pc.greater_equal(s('ymax'), y0))))

def ambil(simpanan, jenis, x0, y0, x1, y1):
    kerja = []
    for k, n, kel in kaki(simpanan, jenis):
        g = [r[0] for r in kel if r[1] <= x1 and r[3] >= x0 and r[2] <= y1 and r[4] >= y0]
        kerja += [(k, n, g[i:i + 2]) for i in range(0, len(g), 2)]
    def satu(w):
        f = pq.ParquetFile(pa.PythonFile(Jauh(w[0], w[1]), 'r'), pre_buffer=True); ada = set(f.schema_arrow.names)
        return di_kotak(f.read_row_groups(w[2], columns=[c for c in JENIS[jenis][1] if c in ada] + ['bbox']), x0, y0, x1, y1)
    with cf.ThreadPoolExecutor(8) as t: return pa.concat_tables(list(t.map(satu, kerja)), promote_options='default')

if __name__ == '__main__':
    simpanan, keluar, *b = sys.argv[1:7]; b = list(map(float, b)); os.makedirs(keluar, exist_ok=True)
    for j in JENIS:
        t = ambil(simpanan, j, *b); pq.write_table(t, f'{keluar}/{j}.parquet'); print(j, t.num_rows, flush=True)
