# Menyisipkan ikon yang dipakai ke web/index.html dan web/admin/index.html, di antara tanda <!-- ikon --> dan <!-- /ikon -->.
# Pakai: python3 -I tools/web/ikon.py <map paket @phosphor-icons/core> <map paket simple-icons>
import os, re, sys
P, M = sys.argv[1], sys.argv[2]
TEBAL = {'x', 'list', 'plus', 'shuffle', 'sign-out', 'arrow-counter-clockwise', 'arrow-square-out', 'caret-down', 'check'}   # yang tipis memakai gaya bold
MEREK = {'tiktok', 'instagram', 'youtube', 'github'}
# gerak lambat: cincin putus-putus dan tanda putar, digambar sendiri
SENDIRI = {'lambat': ('256', '<circle cx="128" cy="128" r="98" fill="none" stroke="currentColor" stroke-width="24" stroke-dasharray="46 31"/><path d="M104 84v88l72-44z"/>')}

def ambil(n):
    if n in SENDIRI: return SENDIRI[n]
    if n in MEREK: f, k = f'{M}/icons/{n}.svg', '24'
    elif n in TEBAL: f, k = f'{P}/assets/bold/{n}-bold.svg', '256'
    else: f, k = f'{P}/assets/fill/{n}-fill.svg', '256'
    isi = ''.join(re.findall(r'<(?:path|circle|rect|polygon)[^>]*/>', open(f).read()))
    assert isi and '<script' not in isi, n
    return k, isi

for berkas, naskah in (('web/index.html', ['web/index.html', 'web/utama.js', 'web/penalti.js', 'web/gocekan.js', 'web/seragam.js', 'web/donasi.js', 'web/saran.js', 'web/langsung.js', 'web/umumkan.js', 'web/atur.js']), ('web/admin/index.html', ['web/admin/index.html', 'web/admin/panel.js'])):
    if not os.path.exists(berkas): continue
    s = open(berkas).read()
    luar = re.sub(r'<!-- ikon -->.*?<!-- /ikon -->', '', s, flags=re.S)
    semua = luar + ''.join(open(n).read() for n in naskah[1:] if os.path.exists(n))
    pakai = sorted(set(re.findall(r'#i-([a-z-]+)', semua)) | set(re.findall(r"ikon\('([a-z-]+)'", semua)) | set(re.findall(r"ikon: '([a-z-]+)'", semua)))
    simbol = ''.join('<symbol id="i-%s" viewBox="0 0 %s %s">%s</symbol>' % (n, *(ambil(n)[0],) * 2, ambil(n)[1]) for n in pakai)
    baru = re.sub(r'<!-- ikon -->.*?<!-- /ikon -->', lambda _: f'<!-- ikon --><svg hidden>{simbol}</svg><!-- /ikon -->', s, flags=re.S)
    open(berkas, 'w').write(baru)
    print(berkas, len(pakai), 'ikon', round(len(simbol) / 1000, 1), 'KB', *pakai)
