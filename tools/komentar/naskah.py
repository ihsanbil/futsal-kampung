"""Naskah komentator kedua. Kunci -> kalimat. Dibacakan tools/komentar/rekam.py ke assets/komentar/rekan/<kunci>_<i>.ogg;
kapan tiap kunci dipakai diatur di scripts/pengamat.gd."""

ISI = {
    # ---------------------------------------------------------------- sebelum mulai
    "sapa_arena": ["Selamat datang di arena! Lampunya terang, tribunnya penuh!", "Malam besar di arena! Semua kursi sudah terisi!"],
    "sapa_gor": ["Selamat datang di gor! Lantainya mengilap, pemainnya siap!", "Gor hari ini ramai sekali! Suaranya sampai ke parkiran!"],
    "sapa_gang": ["Lapangan kampung sudah penuh! Warga berdiri sampai ke pinggir garis!", "Cuacanya cerah! Tukang es pun ikut menonton di lapangan kampung!"],
    "sapa_gang_malam": ["Main malam di lapangan kampung! Lampunya sudah menyala semua!", "Sudah malam, tapi warga tidak ada yang mau pulang!"],
    "lawan": ["Hari ini kita melawan", "Lawan kita kali ini"],
    "lebih_kuat": ["Di atas kertas kita lebih kuat. Tapi jangan lengah!", "Kita diunggulkan hari ini. Buktikan di lapangan!"],
    "lebih_lemah": ["Lawannya berat. Main sabar, jangan gampang kehilangan bola!", "Mereka lebih diunggulkan. Justru di situ serunya!"],
    "seimbang": ["Dua tim sama kuat. Siapa yang lebih tenang, dia yang menang!", "Susah ditebak. Dua-duanya bagus!"],
    "runtun": ["Kita datang dengan modal menang beruntun. Lanjutkan!", "Lagi bagus-bagusnya kita. Menang terus!"],
    "semi": ["Ini semifinal! Kalah, langsung pulang!"],
    "final": ["Ini laga final! Menang sekali lagi, pialanya dibawa pulang!"],
    "teman": ["Lawannya teman sendiri! Yang kalah traktir bakso ya!", "Teman lawan teman! Gengsinya lebih besar dari piala!"],
    # ---------------------------------------------------------------- bola berjalan
    "maju": ["Maju terus!", "Dibawa sendiri!", "Lihat, ada ruang!", "Masih dibawa.", "Berani sekali dia!", "Lari kencang!"],
    "lagi": ["Dia lagi!", "Balik ke dia."],
    "terobos": ["Terobosan!", "Disodorkan ke depan!", "Ada yang mengejar!"],
    "lambung": ["Umpan lambung!", "Diangkat jauh ke depan!", "Bola melayang!"],
    "satu_dua": ["Satu dua! Rapi sekali!", "Main satu dua! Lawan ketinggalan!"],
    "satu_sentuhan": ["Satu sentuhan!", "Langsung dioper lagi!", "Cepat sekali!"],
    "umpan_gaya": ["Umpannya pakai gaya!", "Wah, umpan cantik!"],
    "oper_rapi": ["Operannya rapi! Lawan cuma mengejar bayangan!", "Dari kaki ke kaki. Enak ditonton!", "Bolanya tidak berhenti berputar!", "Nah, begini mainnya! Sabar, lalu tusuk!"],
    "oper_rapi_lawan": ["Lawan enak sekali mengopernya. Tekan dia!", "Jangan dibiarkan! Rapatkan jaraknya!", "Mereka pintar menjaga bola."],
    "potong": ["Dipotong! Bolanya jadi milik kita!", "Umpannya terbaca! Pintar!", "Disambar duluan!"],
    "potong_lawan": ["Aduh, operannya terbaca lawan!", "Dipotong lawan! Hati-hati!", "Operan itu terlalu mudah ditebak."],
    "rebut": ["Direbut! Bersih sekali!", "Bolanya dicuri!", "Dapat! Sekarang serang balik!", "Kakinya cepat sekali!"],
    "rebut_lawan": ["Bolanya lepas!", "Direbut lawan! Cepat turun!", "Kelamaan! Bolanya hilang!"],
    "sapu": ["Tekel bersih! Berani sekali!", "Meluncur, dan kena bolanya!"],
    "sapu_lawan": ["Kena tekel! Bolanya hilang!", "Lawan meluncur, bola lepas!"],
    "blok": ["Diblok! Badannya dipasang!", "Dihalau!"],
    "blok_lawan": ["Diblok lawan!", "Masih mentok di kaki lawan!"],
    "tembak": ["Tembak!", "Dilepaskan!", "Coba dari situ!", "Hajar!"],
    "tembak_lawan": ["Awas, tembakan!", "Lawan menembak!"],
    "geledek_siap": ["Semangat warga sudah penuh! Tendangan geledek siap dipakai!", "Geledeknya siap! Ayo, cari posisi!"],
    "kecele": ["Habis dilewati!", "Lawannya sampai salah arah!", "Duh, kasihan yang menjaga!", "Itu baru namanya gocekan!", "Ke mana tadi larinya?"],
    "kecele_lawan": ["Kita yang dikelabui! Jangan asal maju!", "Aduh, kena tipu!"],
    "juggling": ["Ditimang-timang dulu bolanya!", "Santai sekali, juggling di tengah laga!", "Awas direbut! Jangan kebanyakan gaya!"],
    "salto": ["Salto!", "Berani sekali! Dicoba salto!"],
    "muntah": ["Masih ada bola muntah!", "Bolanya masih liar!"],
    "kiper": ["Aman di tangan kiper!", "Dipeluk kiper!", "Kiper tenang sekali."],
    "kiper_lawan": ["Ditangkap kiper lawan.", "Masih aman buat kiper mereka."],
    # ---------------------------------------------------------------- bola mati
    "sudut": ["Tendangan sudut buat kita! Siapkan orang di tengah!", "Sudut! Ini kesempatan bagus!"],
    "sudut_lawan": ["Tendangan sudut buat lawan. Jaga orangnya!", "Awas! Sudut buat lawan!"],
    "samping": ["Bola keluar. Kita yang tendang.", "Tendangan ke dalam buat kita."],
    "samping_lawan": ["Keluar. Bola lawan.", "Tendangan ke dalam buat lawan."],
    "bebas": ["Tendangan bebas buat kita! Posisinya enak!", "Kita dapat tendangan bebas! Siapa yang mau ambil?"],
    "bebas_lawan": ["Tendangan bebas buat lawan. Pasang badan!", "Bahaya ini. Jaga semua orangnya!"],
    "sepuluh": ["Titik sepuluh meter, tanpa pagar! Ini hadiah besar!"],
    "sepuluh_lawan": ["Pelanggaran keenam! Lawan menendang dari titik sepuluh meter!"],
    "lima": ["Pelanggaran kita sudah lima! Satu lagi, lawan dapat titik sepuluh meter!"],
    "lima_lawan": ["Lawan sudah lima kali melanggar! Satu lagi, kita dapat titik sepuluh meter!"],
    "kuning": ["Kartu kuning! Dia harus hati-hati sekarang!", "Kuning! Wasit tidak ragu!"],
    "kedua": ["Kuning kedua! Artinya merah, dan dia harus keluar!"],
    "merah": ["Kartu merah! Dia harus keluar lapangan!", "Merah! Laga berubah total!"],
    "kurang": ["Kita tinggal empat orang! Bertahan dulu!", "Kalah jumlah. Jangan ada yang malas turun!"],
    "kurang_lawan": ["Lawan kekurangan orang! Serang sekarang!", "Mereka tinggal empat! Manfaatkan!"],
    "lengkap": ["Lima lawan lima lagi!"],
    # ---------------------------------------------------------------- gol
    "gol_pertama": ["Gol pembuka! Awal yang bagus!", "Kita yang duluan mencetak gol!"],
    "gol_samakan": ["Skornya sama lagi! Sekarang siapa pun bisa menang!", "Berhasil disamakan! Pantang menyerah!"],
    "gol_balik": ["Kita berbalik unggul! Dari tertinggal, sekarang di depan!"],
    "gol_perkecil": ["Selisihnya makin tipis! Masih bisa dikejar!", "Satu sudah dibalas! Ayo, lagi!"],
    "gol_jauh": ["Makin jauh! Lawan harus cari cara lain!", "Pesta gol! Ada yang mau tambah lagi?"],
    "gol_unggul": ["Kita di depan lagi!", "Keunggulan kembali ke tangan kita!"],
    "gol_telat": ["Di detik-detik akhir! Jantung saya mau copot!", "Gol di ujung laga! Tidak bisa dipercaya!"],
    "gol_cepat": ["Belum sempat duduk, sudah gol!", "Baru mulai, langsung gol!"],
    "dua_gol": ["Itu gol keduanya hari ini!", "Dua gol! Kakinya lagi panas!"],
    "tiga_gol": ["Tiga gol! Hetrik! Bolanya boleh dibawa pulang!"],
    "banyak_gol": ["Dia lagi, dia lagi! Tidak ada yang bisa menghentikan!"],
    "gol_muntah": ["Bola muntah, langsung disambar!"],
    "gol_bebas": ["Dari tendangan bebas, langsung masuk!"],
    "gol_penalti": ["Penaltinya dieksekusi dengan tenang!"],
    "gol_gocek": ["Dilewati dulu penjaganya, baru ditembak!"],
    "bobol": ["Tenang! Langsung balas!", "Jaga yang di tengah! Jangan semua maju!", "Kehilangan bola di daerah sendiri, itu masalahnya.", "Kiper kita tidak bisa berbuat banyak."],
    "bobol_samakan": ["Lawan menyamakan skor. Mulai lagi dari awal!", "Sama lagi. Jangan patah semangat!"],
    "bobol_balik": ["Sekarang lawan yang di depan. Ayo bangun!"],
    "bobol_jauh": ["Selisihnya makin jauh. Kita harus ubah cara main!", "Pertahanannya bolong. Rapatkan barisan!"],
    "bobol_perkecil": ["Mereka mulai mengejar. Jangan santai!"],
    "tengah": ["Bola kembali ke tengah!", "Kita mulai lagi dari tengah!"],
    # ---------------------------------------------------------------- waktu dan babak
    "menit1": ["Satu menit lagi babak pertama selesai!"],
    "menit2": ["Satu menit terakhir! Semua bisa terjadi!"],
    "detik30": ["Tiga puluh detik lagi!"],
    "detik10": ["Sepuluh detik terakhir!"],
    "butuh_gol": ["Jangan buang waktu! Kita butuh gol!", "Ayo semua maju! Tidak ada yang perlu disimpan!"],
    "satu_gol": ["Satu gol saja cukup buat menang!", "Siapa yang mau jadi pahlawan?"],
    "tahan": ["Tahan bolanya! Tidak usah ambil risiko!", "Kita di depan. Main aman saja!"],
    "jeda_unggul": ["Turun minum, dan kita di depan! Pertahankan!", "Babak pertama milik kita! Jangan kendor!"],
    "jeda_imbang": ["Turun minum. Belum ada yang mau mengalah!", "Imbang di babak pertama. Babak kedua pasti panas!"],
    "jeda_tertinggal": ["Turun minum. Kita tertinggal, tapi masih ada satu babak!", "Belum selesai! Perbaiki pertahanannya, lalu balas!"],
    "jeda_tembak": ["Tembakan kita lebih banyak. Tinggal penyelesaiannya saja!"],
    "jeda_kurang": ["Kita terlalu jarang menembak. Lebih berani di babak kedua!"],
    "jeda_oper": ["Yang saya suka, operan kita rapi sekali!"],
    # ---------------------------------------------------------------- adu penalti
    "adu_kita": ["Giliran kita menendang.", "Pilih pojoknya, tarik napas."],
    "adu_lawan": ["Sekarang lawan yang menendang. Kiper, siap!", "Baca gerakannya, kiper!"],
    "adu_masuk": ["Masuk! Tenang sekali!", "Bersih! Tidak terjangkau!"],
    "adu_masuk_lawan": ["Masuk. Kita harus balas.", "Lawan tidak gemetar."],
    "adu_gagal": ["Gagal! Aduh, sayang sekali!", "Tidak masuk! Semua menutup muka!"],
    "adu_gagal_lawan": ["Gagal! Ini kesempatan kita!", "Tidak masuk! Kiper kita jadi pahlawan!"],
    # ---------------------------------------------------------------- selesai
    "menang_telak": ["Menang telak! Lawan pulang dengan banyak pekerjaan rumah!", "Kemenangan besar! Dari awal sampai akhir kita yang pegang!"],
    "menang_tipis": ["Menang tipis, tapi tetap menang!", "Sampai detik terakhir deg-degan! Kerja bagus!"],
    "kalah_tipis": ["Kalah tipis. Sedikit lagi padahal!", "Sayang sekali. Coba main ulang, pasti bisa!"],
    "kalah_telak": ["Hari yang berat. Latihan dulu, lalu balas!", "Coba turunkan tingkat lawannya, atau perkuat timnya dulu."],
    "seri_akhir": ["Adil. Dua-duanya sama kuat!", "Tidak ada yang kalah hari ini!"],
    "terbaik": ["Pemain terbaik hari ini", "Bintang lapangan hari ini"],
    # ---------------------------------------------------------------- saran, sesuai cara main pemegang HP
    "saran_tembak": ["Sudah lama pegang bola, belum ada tembakan. Coba saja dari situ!", "Ayo tembak! Kalau tidak dicoba, mana mungkin gol!"],
    "saran_oper": ["Jangan dibawa sendiri terus! Temanmu kosong!", "Oper dulu! Napasnya bisa habis!", "Itu ada teman yang berdiri bebas!"],
    "saran_sabar": ["Bolanya gampang hilang. Main pendek dulu!", "Tenang, jangan terburu-buru!"],
    "saran_tekan": ["Lawan pegang bola terus. Ayo rebut!", "Dekati yang bawa bola! Jangan cuma ditunggu!"],
    "saran_ganti": ["Beberapa pemain mulai kehabisan napas. Pikirkan pergantian!", "Kakinya sudah berat semua. Ada cadangan yang segar?"],
    "saran_pojok": ["Kiper mereka lagi bagus. Arahkan bolanya ke pojok!", "Tembakannya banyak, golnya belum. Lebih tenang lagi!"],
    "melenceng": ["Sudah tiga kali melenceng. Yang punya genteng mulai khawatir!", "Sasarannya masih di sebelah situ, bukan di sana!"],
    "puji_kiper": ["Kiper kita kerja keras hari ini! Bantu dia dong!"],
    "puji_gocek": ["Gocekannya hidup semua hari ini!", "Kaki pemain ini isinya sihir semua!"],
    # ---------------------------------------------------------------- obrolan saat laga tenang
    "tebak": ["Yang menonton, coba tebak, siapa yang cetak gol duluan?", "Belum ada gol. Saya pegang es teh, tangan saya yang gemetar!"],
    "fakta": ["Di futsal, kiper cuma boleh pegang bola empat detik di daerahnya sendiri.", "Bola futsal memang lebih berat, jadi pantulannya pendek.",
              "Ingat, pelanggaran keenam langsung berbuah tendangan sepuluh meter.", "Pergantian pemain di futsal bebas. Boleh kapan saja.",
              "Satu tim cuma lima orang. Jadi semua harus ikut lari!"],
    "canda_gang": ["Tukang bakso sampai lupa jualan gara-gara laga ini!", "Pak RT sudah dua kali berdiri dari kursinya!", "Ada yang menonton dari atas pohon. Turun, Bang!",
                   "Itu sandal siapa di pinggir lapangan?", "Ibu-ibu di belakang suaranya paling kencang!"],
    "canda_gor": ["Tribun sebelah kiri tidak berhenti bernyanyi!", "Suara drumnya terasa sampai ke meja kami!", "Lantainya licin sedikit saja, sepatunya langsung berdecit!",
                  "Ada yang bawa kentongan ke dalam gedung. Boleh juga!"],
    "ramai": ["Dengar itu! Penonton makin ramai!", "Warga sudah tidak ada yang duduk!"],
    "seru": ["Laganya makin panas!", "Naik turun terus! Tidak sempat minum!"],
    "skor": ["Skor sementara,", "Yang baru menonton, skornya", "Papan skor menunjukkan"],
    "tanya": ["Masih bisa dikejar tidak, menurutmu?", "Kamu pegang siapa hari ini?"],
}

GOCEK = {"stepover": "Step over!", "feint": "Tipuan badan!", "elastico": "Elastiko!", "putar": "Rulet!", "hocus": "Hokus pokus!", "mcgeady": "Putaran Mekgidi!",
         "berba": "Putaran Berba!", "chop": "Dipotong ala Ronaldo!", "tarik": "Ditarik ke belakang!", "palsu_tembak": "Pura-pura menembak!", "palsu_oper": "Pura-pura mengoper!",
         "gulir": "Digulirkan pakai telapak!", "tumit": "Tumit ke tumit!", "panna": "Lewat kolong!", "pelangi": "Pelangi!", "palsu_pelangi": "Pelangi palsu!", "sombrero": "Sombrero!",
         "tembok": "Dipantulkan ke papan!", "injak_bola": "Berdiri di atas bola!", "blanco": "Bola dijepit, lalu melompat!", "leher": "Bolanya ditaruh di tengkuk!", "keliling": "Keliling dunia!",
         "toe": "Dipotong ujung kaki!", "tiktak": "Tik tak, tik tak!", "gaucho": "Gaucho!", "fenomeno": "Fenomeno!", "hotstep": "Injak, injak, injak!", "raja": "Gaya sang raja!", "romy": "Diseret, lalu disodok!"}

# nama yang mungkin dipakai pemain: bawaan permainan, dan nama panggilan yang umum
NAMA = """Agus Budi Cecep Dedi Eko Feri Gilang Hendra Iwan Joko Kiki Lutfi Maman Nanang Opik Panji Rudi Slamet Tono Ujang Wawan Yudi Zaki Asep Bagas Danu
Ilham Reza Tegar Yoga Adi Andika Arif Aldi Bayu Beni Cahyo Dimas Dodi Edi Fajar Fikri Galih Hadi Hafiz Imam Irfan Jajang Kurnia Leo Made Nyoman Oki Putra
Raka Rian Rizal Surya Taufik Wahyu Yanto Zainal Bimo Damar Eman Gede Harun Jefri Kadek Lukman Mamat Nurdin Rendi Sandi Teguh Togar Ucok Usman Vino Yusuf
Andi Candra Jaka Kemal Nanda Rangga Bilhaq Ihsan Ikhsan Ahmad Muhammad Rizky Rizki Dani Doni Riko Rio Fahmi Farhan Fauzan Haikal Kevin Niko Aan Abdul Ade
Aji Akbar Alif Anton Ari Arya Bambang Bima Bobi Deni Dika Egi Evan Fadil Firman Gani Guntur Haris Heri Hasan Ivan Jamal Joni Malik Maulana Nabil Naufal
Novan Pandu Rafi Rahmat Randi Reno Restu Ridwan Riki Roni Samsul Septian Sigit Soleh Syahrul Toni Udin Viki Wildan Wisnu Yayan Yogi Zidan""".split()

ANGKA = ["kosong", "satu", "dua", "tiga", "empat", "lima", "enam", "tujuh", "delapan", "sembilan"]


def bilang(n):
    if n < 10:
        return ANGKA[n]
    if n < 20:
        return {10: "sepuluh", 11: "sebelas"}.get(n, ANGKA[n % 10] + " belas")
    return ANGKA[n // 10] + " puluh" + (" " + ANGKA[n % 10] if n % 10 else "")


TIM = ["RT 01 Melati", "RT 02 Kenanga", "RT 04 Flamboyan", "RT 05 Cempaka", "RT 06 Anggrek", "RT 07 Dahlia", "RT 08 Teratai", "RT 09 Kamboja",
       "Kel. Sukamaju", "Kel. Sukajadi", "Kel. Mekarsari", "Kel. Tanjung", "Kel. Cibening", "Kel. Kebonsari", "Kel. Rawamangun", "Kel. Pasirjaya",
       "Kec. Ciwaru", "Kec. Lembah Hijau", "Kec. Batu Ampar", "Kec. Sungai Tiga", "Kec. Kalimas", "Kec. Pandan", "Kec. Sidomulyo", "Kec. Bukit Asri",
       "Kota Pelabuhan", "Kota Bunga", "Kota Seribu Sungai", "Kota Pesisir", "Kota Hujan Timur", "Kota Lembah", "Kota Gunung", "Kota Batik",
       "Rajawali Utara", "Banteng Timur", "Elang Barat", "Harimau Selatan", "Badak Tengah", "Merak Raya", "Kijang Pesisir", "Cendrawasih"]


def lafal_tim(n):
    k = n.split()
    if k[0] == "RT":
        return "er te %s, %s" % (bilang(int(k[1])), k[2])
    return n.replace("Kel.", "Kelurahan").replace("Kec.", "Kecamatan")


def kunci(n):
    return "".join(c if c.isalnum() else "_" for c in n.lower())


def semua():
    """[(nama berkas, teks, laju)]"""
    out = [("%s_%d" % (k, i), t, 1.16) for k, v in ISI.items() for i, t in enumerate(v, 1)]
    out += [("gocek_%s_1" % k, t, 1.16) for k, t in GOCEK.items()]
    for n in NAMA:
        out += [("nama_%s_1" % kunci(n), n + ".", 1.1), ("nama_%s_2" % kunci(n), n + "!", 1.16)]
    out += [("nomor_%d_1" % n, "Nomor %s!" % bilang(n), 1.2) for n in range(1, 100)]
    out += [("tim_%s_1" % kunci(n), lafal_tim(n) + "!", 1.12) for n in TIM]
    for a in range(10):
        out.append(("imbang_%d_1" % a, "kosong kosong!" if a == 0 else "%s sama!" % bilang(a), 1.12))
        for b in range(a):
            out += [("unggul_%d_%d_1" % (a, b), "%s %s, untuk kita!" % (bilang(a), bilang(b)), 1.12), ("tinggal_%d_%d_1" % (a, b), "%s %s, untuk lawan." % (bilang(a), bilang(b)), 1.12)]
    return out


if __name__ == "__main__":
    s = semua()
    print(len(s), "rekaman,", sum(len(t) for _, t, _ in s), "huruf")
    assert len({n for n, _, _ in s}) == len(s)
