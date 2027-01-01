#!/usr/bin/env bash
# periksa.sh berkas.aab: syarat unggah Google Play yang bisa dibaca dari berkasnya. Keluar 1 kalau ada yang gagal.
set -uo pipefail
A="$1"; BT="java -jar ${BUNDLETOOL:?}"; gagal=0
cek() { if [ "$2" = ya ]; then echo "PLAY OK    $1"; else echo "PLAY GAGAL $1"; gagal=1; fi; }
$BT validate --bundle="$A" > validasi.txt 2>&1 && v=ya || v=tidak; cek "berkas sah menurut bundletool" $v
$BT dump manifest --bundle="$A" > manifes.xml; $BT dump config --bundle="$A" > setelan.json
ambil() { grep -oE "$1=\"[^\"]*\"" manifes.xml | head -1 | cut -d'"' -f2; }
echo "PLAY       paket $(ambil package), versi $(ambil android:versionName) kode $(ambil android:versionCode), min API $(ambil android:minSdkVersion)"
# nama paket tidak bisa diganti lagi sesudah unggahan pertama
[ "$(ambil package)" = com.haqstudio.futsal27 ] && v=ya || v=tidak; cek "nama paket Play" $v
[ "$(ambil android:targetSdkVersion)" -ge 36 ] && v=ya || v=tidak; cek "target API $(ambil android:targetSdkVersion)" $v
grep -q 'android:debuggable="true"' manifes.xml && v=tidak || v=ya; cek "bukan versi debug" $v
grep -q 'android:testOnly="true"' manifes.xml && v=tidak || v=ya; cek "bukan versi tes" $v
izin="$(grep -oE 'uses-permission[^>]*android:name="[^"]*"' manifes.xml | grep -oE '[A-Za-z0-9_.]+"$' | tr -d '"' | sort -u | tr '\n' ' ')"
sisa="$(tr ' ' '\n' <<< "$izin" | grep -vE '^$|^android\.permission\.(INTERNET|VIBRATE)$|DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION$')"
[ -z "$sisa" ] && v=ya || v=tidak; cek "izin hanya yang dipakai: $izin" $v
grep -q PAGE_ALIGNMENT_16K setelan.json && v=ya || v=tidak; cek "siap halaman memori 16 KB" $v
python3 - "$A" > ukuran.txt <<'P'
import sys, zipfile, collections, struct
z = zipfile.ZipFile(sys.argv[1]); u = collections.Counter(); a = collections.Counter(); buruk = []
for i in z.infolist():
    b = i.filename.split("/"); u[b[0]] += i.compress_size
    if len(b) > 2 and b[1] == "lib":
        a[b[2]] += i.compress_size
        if b[2] == "arm64-v8a":
            d = z.read(i); po, = struct.unpack_from("<Q", d, 32); n, = struct.unpack_from("<H", d, 56)
            for k in range(n):
                t, = struct.unpack_from("<I", d, po + k * 56); al, = struct.unpack_from("<Q", d, po + k * 56 + 48)
                if t == 1 and al < 16384: buruk.append(b[-1])
M = 1048576
for k, v in u.most_common(): print("bagian %s %.1f MB" % (k, v / M))
for k, v in a.items(): print("lib %s %.1f MB" % (k, v / M))
print("dasar", round((u["base"]) / M, 1)); print("aset", round(u["assetPackInstallTime"] / M, 1)); print("buruk", ",".join(sorted(set(buruk))) or "-")
print("abi", ",".join(sorted(a)))
P
sed 's/^/PLAY       /' ukuran.txt
awk '$1=="dasar"{exit !($2<200)}' ukuran.txt && v=ya || v=tidak; cek "bagian dasar di bawah 200 MB" $v
awk '$1=="aset"{exit !($2>200 && $2<1000)}' ukuran.txt && v=ya || v=tidak; cek "kantong aset terisi dan di bawah 1 GB" $v
grep -q "buruk -" ukuran.txt && v=ya || v=tidak; cek "program 64 bit sejajar 16 KB" $v
grep -q "arm64-v8a" ukuran.txt && v=ya || v=tidak; cek "ada program 64 bit" $v
keytool -printcert -jarfile "$A" 2>/dev/null | grep -m1 -E "SHA256:" | sed 's/^ */PLAY       sidik penanda tangan /'
keytool -printcert -jarfile "$A" 2>/dev/null | grep -q "CN=FUTSAL 27" && v=ya || v=tidak; cek "ditandatangani kunci rilis" $v
exit $gagal
