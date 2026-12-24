"""Logo Haq Studio sebagai vektor, digambar ulang dari gambar pemiliknya (24 Des 2026).

python3 -I tools/web/haq.py <folder paket @fontsource/inter>
Hasil: web/aset/haq.svg (tanda dan tulisan) dan web/aset/haq-ikon.svg (tanda saja, untuk tab peramban).
"""
import pathlib, sys
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

HURUF, WEB = pathlib.Path(sys.argv[1]) / "files", pathlib.Path(__file__).resolve().parents[2] / "web/aset"

# tanda: koordinat dalam kotak 1200 x 1200
BIRU = ["60,325 368,148 368,552 698,364 796,425 368,668 368,830 262,770 262,303 140,373 140,806 252,885 180,925 60,858",
        "430,108 528,52 724,168 638,218 528,152 430,204", "872,252 995,325 995,846 915,795 915,375 798,296",
        "526,658 634,598 634,805 848,942 528,1132 330,1015 418,965 528,1030 682,942 526,858"]
TEDUH = ["60,858 140,806 252,885 180,925", "528,52 724,168 638,218 528,152", "528,1030 682,942 848,942 528,1132", "872,252 995,325 915,375 798,296"]
LAPIS = ["262,303 262,330 162,388 162,797 278,870 252,885 140,806 140,373", "430,204 528,152 638,218 624,230 528,178 430,229",
         "798,296 915,375 915,795 890,779 890,384 768,312", "418,965 440,953 528,1004 658,930 682,942 528,1030"]
JINGGA = ["722,675 1140,942 972,942 722,785", "526,357 865,160 893,173 526,385", "163,1012 455,838 455,866 188,1022"]


def segi(daftar, isi):
    return "".join(f'<path fill="{isi}" d="M{t.replace(" ", "L")}z"/>' for t in daftar)


WARNA = ('<linearGradient id="b" gradientUnits="userSpaceOnUse" x1="300" y1="150" x2="620" y2="1130"><stop stop-color="#1fe4f2"/><stop offset=".5" stop-color="#19bcd8"/><stop offset="1" stop-color="#2a93bd"/></linearGradient>'
         '<linearGradient id="j" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#ff8a1c"/><stop offset="1" stop-color="#ff6a00"/></linearGradient>')
TANDA = "<g stroke=\"#6ff5fb\" stroke-width=\"7\">" + segi(BIRU, "url(#b)") + "</g>" + segi(TEDUH, "#0b4a7a40") + segi(LAPIS, "#c98256") + segi(JINGGA, "url(#j)")


def tulis(berkas, kata, x, tinggi, rapat=0):
    """Tulisan menjadi garis bentuk; `tinggi` = tinggi huruf besar."""
    f = TTFont(HURUF / berkas); g, peta, lebar = f.getGlyphSet(), f.getBestCmap(), f["hmtx"]
    s, d = tinggi / f["OS/2"].sCapHeight, []
    for h in kata:
        n = peta[ord(h)]; pen = SVGPathPen(g, ntos=lambda v: f"{v:.1f}".rstrip("0").rstrip("."))
        g[n].draw(TransformPen(pen, (s, 0, 0, -s, x, 0))); d.append(pen.getCommands()); x += lebar[n][0] * s + rapat
    return "".join(d), x


if __name__ == "__main__":
    # ukuran dan letak tulisan diukur dari gambar aslinya, dalam satuan tanda (1 titik gambar = 5 satuan)
    haq, _ = tulis("inter-latin-700-normal.woff2", "HAQ", 1258, 368, 0)
    studio, x = tulis("inter-latin-400-normal.woff2", "STUDIO", 2532, 368, -9)
    perak = '<linearGradient id="p" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#b9cad6"/><stop offset=".5" stop-color="#dbe7ef"/><stop offset=".52" stop-color="#93a9b8"/><stop offset="1" stop-color="#a9bfcc"/></linearGradient>'
    (WEB / "haq.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="50 40 {round(x) - 50} 1104"><defs>{WARNA}{perak}</defs>{TANDA}<g transform="translate(0 774)"><path fill="#fff" d="{haq}"/><path fill="url(#p)" d="{studio}"/></g></svg>\n')
    (WEB / "haq-ikon.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><defs>{WARNA}</defs><rect width="64" height="64" rx="13" fill="#0c121e"/><g transform="translate(5.2 5.500) scale(.0447)">{TANDA}</g></svg>\n')
