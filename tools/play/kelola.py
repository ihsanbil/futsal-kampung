#!/usr/bin/env python3
"""Mengurus game di Play Console lewat Google Play Android Developer API.

  kelola.py cek                     lihat keadaan: versi, jalur uji, halaman toko
  kelola.py toko                    isi teks dan gambar halaman toko (docs/PLAYSTORE.md, docs/foto/play)
  kelola.py penguji JALUR           pasang grup Google penguji (daftar email hanya bisa lewat Play Console)
  kelola.py unggah BERKAS.aab JALUR simpan versi baru sebagai draf di jalur uji (internal atau alpha)

Tanpa --simpan semuanya hanya dicoba lalu dibuang. Alat ini tidak bisa merilis ke umum: versi selalu disimpan
sebagai draf di jalur uji, dan tombol rilisnya tetap milik pemilik akun.
Kuncinya dari PLAY_KUNCI (isi berkas JSON service account), tidak pernah dicetak.
"""
import base64, json, os, re, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

PAKET, BAHASA = 'com.haqstudio.futsal27', 'id'
DASAR = os.environ.get('PLAY_ALAMAT', 'https://androidpublisher.googleapis.com')
AKAR = Path(__file__).resolve().parents[2]
JALUR = ('internal', 'alpha')
GRUP = 'futsal-27@googlegroups.com'


def b64(b): return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def karcis():
    """Tukar kunci dengan karcis masuk satu jam."""
    isi = os.environ.get('PLAY_KUNCI', '').strip()
    if not isi: sys.exit('PLAY belum ada kunci: secret PLAY_KUNCI masih kosong')
    try: k = json.loads(isi); surel, rahasia = k['client_email'], k['private_key']
    except (ValueError, KeyError, TypeError): sys.exit('PLAY kunci salah bentuk: tempel seluruh isi berkas JSON, dari { sampai }')
    tukar = os.environ.get('PLAY_TUKAR', 'https://oauth2.googleapis.com/token')
    kini = int(time.time())
    badan = b64(b'{"alg":"RS256","typ":"JWT"}') + '.' + b64(json.dumps({
        'iss': surel, 'scope': 'https://www.googleapis.com/auth/androidpublisher', 'aud': tukar, 'iat': kini, 'exp': kini + 3600}).encode())
    with tempfile.NamedTemporaryFile('w') as f:      # mkstemp: hanya bisa dibaca pemiliknya, hilang sesudah dipakai
        f.write(rahasia); f.flush()
        teken = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', f.name], input=badan.encode(), capture_output=True)
    if teken.returncode: sys.exit('PLAY kunci rusak: bagian private_key tidak terbaca')
    data = urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'assertion': badan + '.' + b64(teken.stdout)}).encode()
    return kirim(urllib.request.Request(tukar, data))['access_token']


class Sibuk(Exception): pass      # Google sendiri yang sedang galat (5xx), boleh dicoba lagi


def kirim(req, tunggu=60):
    try:
        with urllib.request.urlopen(req, timeout=tunggu) as r: return json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        teks = e.read().decode(errors='replace')
        try: d = json.loads(teks); pesan = d['error']['message'] if isinstance(d['error'], dict) else d.get('error_description', d['error'])
        except (ValueError, KeyError, TypeError): pesan = teks[:300]
        raise (Sibuk if e.code >= 500 else SystemExit)(f'PLAY ditolak Google ({e.code}): {pesan}')


class Suntingan:
    """Satu kumpulan perubahan. Tidak ada yang berlaku sebelum `tutup(simpan=True)`."""
    def __init__(self): self.karcis = karcis(); self.id = self.minta('POST', '', {})['id']
    def minta(self, cara, jalan, isi=None, berkas=None, jenis='application/json', tunggu=60):
        pangkal = DASAR + ('/upload' if berkas else '') + f'/androidpublisher/v3/applications/{PAKET}/edits'
        kepala = {'Authorization': 'Bearer ' + self.karcis, 'Content-Type': jenis}
        if berkas: kepala['Content-Length'] = str(os.path.getsize(berkas))
        for ke in range(1, 5):
            data = open(berkas, 'rb') if berkas else json.dumps(isi).encode() if isi is not None else None
            try: return kirim(urllib.request.Request(pangkal + jalan + ('?uploadType=media' if berkas else ''), data, kepala, method=cara), tunggu)
            except Sibuk as e:
                # penyimpanan akhir tidak diulang sendiri: bisa jadi sebenarnya sudah masuk, jadi dicek dulu dengan `cek`
                if ke == 4 or ':commit' in jalan: sys.exit(str(e))
                time.sleep(float(os.environ.get('PLAY_JEDA', 3)) * ke)
    def di(self, cara, jalan, *a, **k): return self.minta(cara, f'/{self.id}{jalan}', *a, **k)
    def tutup(self, simpan):
        self.di('POST', ':validate', {})
        if simpan: self.di('POST', ':commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW', {})      # bawaannya membatalkan peninjauan yang sedang jalan; print('PLAY tersimpan di Play Console')
        else: self.di('DELETE', ''); print('PLAY percobaan lolos, tidak ada yang disimpan')


def teks_toko():
    """Teks halaman toko cuma ditulis di satu tempat: kutipan di docs/PLAYSTORE.md."""
    t = (AKAR / 'docs/PLAYSTORE.md').read_text(encoding='utf-8')
    def ambil(judul, batas):
        m = re.search(rf'^{judul}:\n\n((?:>.*\n)+)', t, re.M)
        isi = '\n'.join(b[1:].strip() for b in m[1].strip().split('\n')) if m else ''
        if not 0 < len(isi) <= batas: sys.exit(f'PLAY {judul}: {len(isi)} huruf, batasnya {batas}')
        return isi
    return {'language': BAHASA, 'title': ambil('Nama', 30), 'shortDescription': ambil('Deskripsi singkat', 80), 'fullDescription': ambil('Deskripsi panjang', 4000)}


def isi_sekarang(s):
    for h in s.di('GET', '/listings').get('listings', []):
        gambar = {j: len(s.di('GET', f"/listings/{h['language']}/{j}").get('images', [])) for j in ('icon', 'featureGraphic', 'phoneScreenshots', 'sevenInchScreenshots', 'tenInchScreenshots')}
        print('PLAY halaman toko', h['language'], '|', h.get('title'), '|', h.get('shortDescription', ''), '| panjang', len(h.get('fullDescription', '')), '| gambar', gambar)


def cek(s):
    for b in s.di('GET', '/bundles').get('bundles', []): print('PLAY berkas versi', b['versionCode'])
    for j in s.di('GET', '/tracks').get('tracks', []):
        for r in j.get('releases', []): print('PLAY jalur', j['track'], r.get('name', ''), r.get('status'), r.get('versionCodes', []))
    isi_sekarang(s)
    print('PLAY kunci bekerja')


def toko(s):
    print('PLAY sebelumnya:'); isi_sekarang(s)
    s.di('PATCH', '/details', {'defaultLanguage': BAHASA, 'contactWebsite': 'https://haqstudio.my.id', 'contactEmail': 'admin@haqstudio.my.id'})
    s.di('PUT', f'/listings/{BAHASA}', teks_toko())
    foto = AKAR / 'docs/foto/play'; layar = sorted(foto.glob('[0-9]-*.jpg'))
    for jenis, daftar in {'icon': [AKAR / 'icon.png'], 'featureGraphic': [foto / 'fitur.png'], 'phoneScreenshots': layar, 'sevenInchScreenshots': layar, 'tenInchScreenshots': layar}.items():
        s.di('DELETE', f'/listings/{BAHASA}/{jenis}')
        for f in daftar: s.di('POST', f'/listings/{BAHASA}/{jenis}', berkas=f, jenis='image/png' if f.suffix == '.png' else 'image/jpeg', tunggu=120)
        ada = len(s.di('GET', f'/listings/{BAHASA}/{jenis}').get('images', []))
        if ada != len(daftar): sys.exit(f'PLAY gambar {jenis} ada {ada}, seharusnya {len(daftar)}. Jalankan lagi')
        print('PLAY gambar', jenis, ada)


def unggah(s, berkas, jalur):
    if jalur not in JALUR: sys.exit(f'PLAY jalur harus salah satu dari {JALUR}')
    catatan = (AKAR / 'tools/play/catatan.txt').read_text(encoding='utf-8').strip()
    if not 0 < len(catatan) <= 500: sys.exit(f'PLAY catatan rilis {len(catatan)} huruf, batasnya 500')
    kode = s.di('POST', '/bundles', berkas=berkas, jenis='application/octet-stream', tunggu=1200)['versionCode']
    s.di('PUT', f'/tracks/{jalur}', {'track': jalur, 'releases': [{'status': 'draft', 'versionCodes': [str(kode)], 'releaseNotes': [{'language': BAHASA, 'text': catatan}]}]})
    print('PLAY versi', kode, 'jadi draf di jalur', jalur)


def penguji(s, jalur):
    if jalur not in JALUR: sys.exit(f'PLAY jalur harus salah satu dari {JALUR}')
    lama = s.di('GET', f'/testers/{jalur}').get('googleGroups', [])
    s.di('PUT', f'/testers/{jalur}', {'googleGroups': sorted({*lama, GRUP})})
    print('PLAY grup penguji', jalur, 'sebelumnya', lama, 'sekarang', s.di('GET', f'/testers/{jalur}').get('googleGroups', []))


def utama(a):
    simpan = '--simpan' in a; a = [x for x in a if x != '--simpan']
    kerja = {'cek': (cek, 0), 'toko': (toko, 0), 'penguji': (penguji, 1), 'unggah': (unggah, 2)}
    if not a or a[0] not in kerja or len(a) - 1 != kerja[a[0]][1]: sys.exit(__doc__)
    s = Suntingan(); kerja[a[0]][0](s, *a[1:]); s.tutup(simpan and a[0] != 'cek')


if __name__ == '__main__': utama(sys.argv[1:])
