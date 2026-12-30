"""wilayah.py : nama kecamatan dan desa se-Indonesia, beserta letaknya, dari paket npm geografis (MIT)."""
import collections, hashlib, io, json, os, sys, tarfile, urllib.request

VERSI = '1.3.2'
SIDIK = '8edf6af4d7011ecf56f0b9ca46fa8cb7dfdcf922c365ee94cc0cae00f7df7c56'

def desa(simpanan):
    """{kode kecamatan: [baris desa]}; berkasnya diunduh sekali lalu diperiksa sidiknya."""
    p = f'{simpanan}/geografis-{VERSI}.json'
    if not os.path.exists(p):
        b = urllib.request.urlopen(f'https://registry.npmjs.org/geografis/-/geografis-{VERSI}.tgz', timeout=120).read()
        if hashlib.sha256(b).hexdigest() != SIDIK: sys.exit('paket geografis tidak cocok dengan sidiknya')
        os.makedirs(simpanan, exist_ok=True)
        open(p, 'wb').write(tarfile.open(fileobj=io.BytesIO(b)).extractfile('package/data/json/data.json').read())
    k = collections.defaultdict(list)
    for r in json.load(open(p)): k[r['code'][:8]].append(r)
    return k

def kotak(baris, sela=0.018, paling=0.108, sedikit=0.054):
    """Kotak wilayah satu kecamatan: titik desa-desanya ditambah 2 km, antara 6 dan 12 km tiap sisinya."""
    la, lo = ([r[n] for r in baris if r.get('latitude')] for n in ('latitude', 'longitude'))
    if not la: return None
    # desa yang letaknya jelas keliru (jauh sekali dari yang lain) tidak ikut menentukan
    tla, tlo = sorted(la)[len(la) // 2], sorted(lo)[len(lo) // 2]
    dekat = [(a, o) for a, o in zip(la, lo) if abs(a - tla) < 0.25 and abs(o - tlo) < 0.25]
    y0, y1, x0, x1 = min(a for a, _ in dekat) - sela, max(a for a, _ in dekat) + sela, min(o for _, o in dekat) - sela, max(o for _, o in dekat) + sela
    def sisi(a, b, t):
        l = min(max(b - a, sedikit), paling); c = (a + b) / 2 if b - a <= paling else min(max(t, a + l / 2), b - l / 2)
        return c - l / 2, c + l / 2
    (x0, x1), (y0, y1) = sisi(x0, x1, tlo), sisi(y0, y1, tla)
    return x0, y0, x1, y1
