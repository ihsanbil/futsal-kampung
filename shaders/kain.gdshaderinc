// Warna dasar kain menurut bagian badan dan motifnya; dasar dan hias sudah linear. diam: letak titik saat berdiri diam,
// pola: COLOR.a. Dipakai kain.gdshader (dekat) dan jauh.gdshader (kamera laga), jadi seragamnya selalu sama.
float acak2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// pengganti step dan garis berulang yang lebarnya paling sedikit satu piksel, supaya kerah dan garis kain tidak bergerigi
float tepi(float batas, float x) {
	return clamp((x - batas) / (fwidth(x) * 1.2 + 1e-5) + 0.5, 0.0, 1.0);
}

float garis_tepi(float x) {
	float d = 0.25 - abs(fract(x) - 0.75);      // positif di paruh kedua
	return clamp(d / (fwidth(x) * 1.2 + 1e-5) + 0.5, 0.0, 1.0);
}

// hitam kain tetap memantulkan cahaya, supaya lipatannya terbaca
vec3 angkat_hitam(vec3 c) {
	return c + 0.026 * (1.0 - smoothstep(0.0, 0.12, dot(c, vec3(0.3, 0.6, 0.1))));
}

// Corak yang dijual di toko, dipakai kaus, celana, dan kaus kaki. q: letak di kain dalam kotak satuan; hasilnya 0 dasar, 1 hias.
float corak_kawung(vec2 q) {
	vec2 r = abs(fract(q) - 0.5);
	float d = length(vec2(r.x + r.y, (r.x - r.y) * 2.1) - vec2(0.46, 0.0));      // empat biji di tiap silang
	return (1.0 - tepi(0.31, d)) * tepi(0.10, d) + (1.0 - tepi(0.07, length(r)));
}

float corak_awan(vec2 q) {
	// mega mendung: awan bertumpuk, tiap lapis bergaris tepi
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 r = fract(q) - vec2(0.5, 0.18);
	float d = min(length(r * vec2(1.0, 1.25)), min(length((r - vec2(0.27, -0.03)) * vec2(1.2, 1.5)), length((r + vec2(0.27, 0.03)) * vec2(1.2, 1.5))) + 0.09);
	return garis_tepi(d * 6.0) * (1.0 - tepi(0.50, d));
}

float corak_kotak(vec2 q) {
	return abs(garis_tepi(q.x * 0.5) - garis_tepi(q.y * 0.5));
}

float corak_bintang(vec2 q) {
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 r = fract(q) - 0.5;
	float a = abs(fract(atan(r.x, -r.y) / 1.2566 + 0.5) - 0.5) * 1.2566;
	return 1.0 - tepi(0.0, length(r) * (cos(a) + sin(a) * 1.9) - 0.30);
}

vec3 warna_kain(vec3 dasar, vec3 hias, int bagian, int motif, vec3 diam, float pola) {
	vec3 c = mix(vec3(dot(dasar, vec3(0.3, 0.6, 0.1))), dasar, 0.9) * 0.88 + 0.012;     // kain tidak pernah semurni cat layar
	c = angkat_hitam(c);
	hias = angkat_hitam(hias);
	float ax = abs(diam.x);
	if (bagian == 0) {
		float badan = 1.0 - tepi(diam.y > 1.33 ? 0.158 : (motif == 1 ? 0.2035 : 0.200), ax);      // garis tegak berhenti tepat di batas garisnya
		if (motif == 1) {
			// punggung polos di tempat nomor, seperti jersey bergaris sungguhan
			float punggung = (1.0 - tepi(0.166, ax)) * tepi(1.155, diam.y) * (1.0 - tepi(1.452, diam.y)) * step(diam.z, 0.0);
			c = mix(c, hias, garis_tepi(diam.x * 11.0 + 0.25) * badan * (1.0 - punggung));
		} else if (motif == 2) {
			float s = diam.y - 1.24 - diam.x * 1.15 * sign(diam.z + 0.01);
			c = mix(c, hias, tepi(abs(s), 0.055) * badan);
		} else if (motif == 3) {
			c = mix(c, hias, tepi(0.0, diam.x));
		} else if (motif == 5) {
			// hias = dasar kaus dalam; tepi rompi berpelipit gelap
			float leher = length(vec2(diam.x * 0.95, (diam.y - 1.50) * 0.62));
			float batas = max(ax - 0.150 - 0.02 * smoothstep(1.25, 1.05, diam.y), 0.092 - leher);
			vec3 r = c;
			c = mix(hias * 0.9, vec3(0.03), smoothstep(0.012, 0.006, abs(batas)));
			c = mix(c, r, tepi(batas, -0.006));
			c *= 1.0 - 0.35 * smoothstep(0.05, 0.0, batas) * tepi(0.006, batas);
		} else if (motif == 6) {
			// gelombang: dari bawah ke atas makin pudar, bertepi ombak
			float o = diam.y + 0.028 * sin(diam.x * 17.0 + diam.z * 9.0) + 0.012 * sin(diam.x * 41.0 + 1.3);
			c = mix(c, hias, (0.35 + 0.65 * smoothstep(1.34, 1.02, diam.y)) * (1.0 - smoothstep(1.24, 1.255, o)));
			c = mix(c, mix(c, hias, 0.55), smoothstep(1.262, 1.270, o) * (1.0 - smoothstep(1.300, 1.308, o)));
			c = mix(c, mix(c, hias, 0.28), smoothstep(1.316, 1.324, o) * (1.0 - smoothstep(1.352, 1.360, o)));
		} else if (motif == 7) {
			// geometris: pecahan segitiga
			vec2 q = vec2(diam.x + diam.z * 0.25, diam.y) * vec2(9.0, 10.5);
			vec2 u = fract(q);
			float k = acak2(floor(q) + step(u.x + u.y, 1.0) * 17.0);
			c = mix(c, hias, step(0.62, k) * (0.35 + 0.65 * fract(k * 7.3)) * smoothstep(1.46, 1.36, diam.y));
		} else if (motif == 8) {
			// loreng kotak kecil
			vec2 q = vec2(diam.x + diam.z * 0.4, diam.y) * 62.0;
			float k = acak2(floor(q / 4.0)) * 0.55 + acak2(floor(q / 2.0) + 9.0) * 0.30 + acak2(floor(q)) * 0.15;
			c = mix(c, hias, step(0.56, k) * 0.9);
			c *= 1.0 - 0.35 * step(k, 0.30);
		} else if (motif == 9) {
			// garis cepat: goresan miring yang makin rapat ke bawah kanan
			float s = diam.y + diam.x * 0.95 * sign(diam.z + 0.01);
			float n = floor(s * 34.0);
			float a = acak2(vec2(n, 3.0));
			float ujung = diam.x * sign(diam.z + 0.01) + 0.22 * a;
			c = mix(c, hias, step(0.45, a) * smoothstep(-0.10, 0.10, ujung) * step(0.18, fract(s * 34.0)));
		} else if (motif == 4) {
			c = mix(c, hias, tepi(abs(diam.y - 1.27), 0.045) * badan);
		} else if (motif == 10) {
			c = mix(c, hias, corak_kawung(vec2(diam.x + diam.z * 0.35, diam.y) * 11.0) * 0.92);
		} else if (motif == 11) {
			c = mix(c, hias, corak_awan(vec2(diam.x + diam.z * 0.35, diam.y * 1.35) * 5.6) * mix(0.35, 0.95, smoothstep(1.42, 1.08, diam.y)));
		} else if (motif == 12) {
			c = mix(c, hias, corak_kotak(vec2(diam.x + 0.0375, diam.y) * 13.33) * badan);
		} else if (motif == 13) {
			// api naik dari bawah, dua lapis
			float l = abs(fract(diam.x * 9.0 + diam.z * 2.0 + 0.07 * sin(diam.y * 40.0)) - 0.5);
			float k = abs(fract(diam.x * 9.0 + diam.z * 2.0 + 0.5) - 0.5);
			c = mix(c, hias, (1.0 - tepi(1.02 + 0.52 * l, diam.y)) * step(ax, 0.2));
			c = mix(c, mix(hias, vec3(1.0, 0.72, 0.08), 0.75), (1.0 - tepi(0.96 + 0.40 * k, diam.y)) * step(ax, 0.2));
		} else if (motif == 14) {
			c = mix(c, hias, corak_bintang(vec2(diam.x + 0.05, diam.y) * 10.0) * 0.95);
		} else if (motif == 15) {
			c = mix(c, hias, tepi(0.84, fract(diam.x * 34.0 + 0.5)) * badan * 0.9);
		}
		if (motif != 5) {
			c = mix(c, hias, max(tepi(0.327, ax), tepi(0.6, pola)));      // ujung lengan dan kerah
		}
		c *= 1.0 - 0.22 * smoothstep(0.06, 0.0, abs(pola - 0.58));
	} else if (bagian == 1) {
		if (motif == 0) {
			c = mix(c, hias, tepi(0.12, ax) * tepi(abs(diam.z + 0.005), 0.016));
		} else if (motif == 2) {      // potongan samping lebar
			c = mix(c, hias, tepi(0.128, ax + 0.10 * (0.86 - diam.y)));
		} else if (motif == 3) {
			c = mix(c, hias, corak_kawung(vec2(diam.x + diam.z * 0.35, diam.y) * 11.0) * 0.92);
		} else if (motif == 4) {
			vec2 q = vec2(diam.x + diam.z * 0.4, diam.y) * 62.0;
			c = mix(c, hias, step(0.56, acak2(floor(q / 4.0)) * 0.55 + acak2(floor(q / 2.0) + 9.0) * 0.30 + acak2(floor(q)) * 0.15) * 0.9);
		} else if (motif == 5) {      // hanya pita di kelim
			c = mix(c, hias, 1.0 - tepi(0.628, diam.y));
		}
		c *= 1.0 - 0.18 * tepi(diam.y, 0.708) * tepi(0.703, diam.y);     // jahitan kelim
	} else if (bagian == 2) {
		if (motif == 0) {
			c = mix(c, hias, tepi(0.382, diam.y));
		} else if (motif == 2) {
			c = mix(c, hias, tepi(0.332, diam.y) * (1.0 - garis_tepi(diam.y * 36.0)));      // berlapis cincin
		} else if (motif == 3) {
			c = mix(c, hias, garis_tepi(diam.y * 13.0));
		} else if (motif == 4) {      // zigzag
			float s = diam.y * 16.0 + 1.1 * abs(fract(atan(diam.x - sign(diam.x) * 0.13, diam.z + 0.03) * 1.2732) - 0.5);
			c = mix(c, hias, garis_tepi(s) * tepi(0.16, diam.y));
		}
	} else if (motif == 1) {
		// penyangga lutut: cincin di tempurung, dan pita di tepi atas dan bawah
		c = mix(c, hias, smoothstep(0.62, 0.56, pola));
		c = mix(c, vec3(0.62, 0.60, 0.56), tepi(0.561, diam.y) + tepi(diam.y, 0.439));
	} else if (motif == 2) {
		// telapak karet pucat, tali pergelangan gelap, garis jari
		c = mix(c, hias, tepi(0.45, pola));
		c = mix(c, vec3(0.03), step(ax, 0.740) * step(0.710, ax));
		c *= 1.0 - 0.45 * step(0.775, ax) * smoothstep(0.35, 0.5, abs(fract(ax * 30.0) - 0.5)) * step(pola, 0.45);
	} else if (motif == 3) {
		c *= 0.86 + 0.14 * smoothstep(0.0, 0.25, fract((diam.y * 1.0 + diam.z * 0.35 + diam.x * 0.2) * 55.0));      // lilitan
	} else if (motif == 4) {
		vec2 q = vec2(atan(diam.x, diam.z - 0.02) * 3.2, diam.y * 34.0);
		q.x += 0.5 * step(1.0, mod(floor(q.y), 2.0));
		vec2 r = fract(q) - 0.5;
		float bunga = length(r) + 0.09 * cos(atan(r.y, r.x) * 4.0);
		c = mix(c, hias, smoothstep(0.30, 0.26, bunga) * smoothstep(0.12, 0.16, bunga) * 0.8);
	} else {
		c = mix(c, hias, tepi(0.5, pola));
	}
	return c;
}

// rompi latihan: selapis kain longgar di luar kaus, menggantung lebar di bawah
float selapis_rompi(float x, float pola) {
	return (1.0 - smoothstep(0.165, 0.185, abs(x))) * (1.0 - step(0.5, pola));
}

// bagian celana yang tertutup kaus ditarik ke dalam, supaya tidak tembus saat ujung kaus terdorong ke badan
float pinggang_celana(float y) {
	return 0.004 * smoothstep(0.885, 0.915, y) + 0.034 * smoothstep(0.915, 0.955, y);
}

// Gerak kain satu pemain, diisi rupa.gd tiap bingkai (ruang model): pangkal dan ujung paha kiri, pangkal dan ujung paha kanan,
// lalu arah samping paha kiri dan kanan (ikut puntirannya). w pertama 0 = tidak dihitung.
uniform vec4 paha[6];

// Ujung kaus menggantung dari pinggang; paha yang terangkat mendorongnya keluar dan kainnya terhampar di atas paha.
// Kaus tergantung dari pinggul, celana ikut paha: tiap titik kaus dihitung juga letaknya kalau ikut paha, dan kalau letak itu lebih
// luar, kausnya didorong sampai ke sana. Angkanya diukur di 175 pose: kain celana yang tembus rata-rata 0,3 cm2 tiap arah pandang.
// diam di dua fungsi ini = letak kain sebenarnya saat diam (CUSTOM0), bukan letak pola (UV2) yang dipakai corak.
void dorong_paha(inout vec3 v, inout vec3 n, vec3 diam) {
	if (diam.y > 1.03 || paha[0].w < 0.5) {
		return;
	}
	for (int i = 0; i < 4; i += 2) {
		float sisi = i == 0 ? 1.0 : -1.0;
		// letak diamnya terhadap pangkal paha: searah paha, ke depan, ke samping luar
		vec3 r0 = diam - vec3(sisi * 0.095, 0.895, 0.0);
		float a0 = r0.z * 0.0505 - r0.y * 0.9987;
		vec2 e0 = vec2(r0.x * sisi, r0.y * 0.0505 + r0.z * 0.9987);
		float ikut = smoothstep(-0.12, 0.0, a0) * smoothstep(-0.17, -0.05, e0.x);
		vec3 d = normalize(paha[i + 1].xyz - paha[i].xyz);
		vec3 l = paha[4 + i / 2].xyz * sisi;
		l = normalize(l - d * dot(l, d));
		vec3 u = cross(d, l) * sisi;
		vec3 r = v - paha[i].xyz;
		vec2 h = normalize(e0 / vec2(e0.x > 0.0 ? 0.0104 : 0.0256, e0.y > 0.0 ? 0.0164 : 0.0144) + 0.00001);      // arah luar kain celana di titik itu
		vec3 luar = l * h.x + u * h.y;
		float kurang = ikut * smoothstep(-0.10, 0.0, dot(r, d)) * (dot(h, e0) + 0.006 - dot(r, luar));
		float naik = 0.5 * (kurang + sqrt(kurang * kurang + 0.0001)) * smoothstep(-0.02, 0.01, kurang);      // mulus, tanpa lipatan tajam di batasnya
		v += luar * naik;
		// yang masih di dalam celana keluar lewat jalan terpendek
		r = v - paha[i].xyz;
		vec2 e = vec2(dot(r, l), dot(r, u));
		float jauh = max(length(e), 0.001);
		e /= jauh;
		kurang = inversesqrt(dot(e * e, 1.0 / vec2(e.x > 0.0 ? 0.0121 : 0.0256, e.y > 0.0 ? 0.0182 : 0.0160))) * sqrt(clamp(1.0 + dot(r, d) / 0.13, 0.0, 1.0)) - jauh;
		float keluar = 0.5 * (kurang + sqrt(kurang * kurang + 0.00004)) * smoothstep(-0.012, 0.006, kurang) * smoothstep(-0.12, -0.03, a0) * smoothstep(0.02, 0.06, jauh);
		v += (l * e.x + u * e.y) * keluar;
		n = normalize(mix(n, luar, 0.75 * smoothstep(0.01, 0.07, naik)));
	}
}

// corak sepatu menurut letak di gambarnya
vec3 pola_sepatu(vec3 a, vec3 b, int pola, vec2 uv) {
	if (pola == 1) {
		return mix(a, b, step(0.5, uv.y));
	} else if (pola == 2) {
		return mix(a, b, smoothstep(0.15, 0.85, uv.y));
	} else if (pola == 3) {
		return mix(a, b, step(0.62, fract((uv.x + uv.y) * 7.0)));
	} else if (pola == 4) {      // petir
		float s = uv.y * 5.0 + 0.9 * abs(fract(uv.x * 5.0) - 0.5);
		return mix(a, b, step(0.60, fract(s)));
	} else if (pola == 5) {      // sisik
		vec2 q = uv * vec2(13.0, 17.0);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float d = length(fract(q) - vec2(0.5, 0.0));
		return mix(a, b, smoothstep(0.25, 0.75, d));
	} else if (pola == 6) {      // karbon
		vec2 q = floor(uv * 34.0);
		return mix(a, b, 0.55 * step(0.5, fract((q.x + q.y) * 0.25)) + 0.12 * fract((uv.x - uv.y) * 34.0));
	} else if (pola == 7) {      // cipratan cat
		vec2 q = uv * 15.0;
		float k = acak2(floor(q)) * 0.4;
		return mix(a, b, 1.0 - smoothstep(k * 0.9, k * 0.9 + 0.05, length(fract(q) - 0.5 - 0.25 * (vec2(acak2(floor(q) + 3.0), acak2(floor(q) + 7.0)) - 0.5))));
	} else if (pola == 8) {
		vec2 r = abs(fract(uv * 12.0) - 0.5);
		float d = length(vec2(r.x + r.y, (r.x - r.y) * 2.1) - vec2(0.46, 0.0));
		return mix(a, b, smoothstep(0.33, 0.29, d) * smoothstep(0.08, 0.12, d) + smoothstep(0.08, 0.05, length(r)));
	}
	return a;
}

// q: gambar sepatu_isi (terang, warna kedua, warna tetap, nadanya; dua yang tengah penuh berarti sol). sol: 0 putih, 1 hitam, 2 karet cokelat, 3 warna kedua.
vec3 warna_sepatu(vec4 q, vec3 a, vec3 b, int pola, int sol, vec2 uv) {
	vec2 p = fract(uv * vec2(2.0, 5.0)) * vec2(5.6, 2.05);      // satu petak per bentuk; dijadikan bujur sangkar di kulit sepatu
	vec3 k = sol == 0 ? vec3(0.84, 0.83, 0.80) : (sol == 1 ? vec3(0.022) : (sol == 2 ? vec3(0.40, 0.19, 0.07) : b));
	vec3 c = mix(pola_sepatu(a, b, pola, p), b, q.g);
	return mix(c, mix(vec3(q.a * q.a), k, smoothstep(0.6, 0.9, q.g)), q.b) * q.r * 1.33;
}

// Ayunan ujung celana ditahan paha di dalamnya: kain hanya boleh menjauh dari paha, tidak menembusnya. s = ayunan, diam = letak saat diam.
vec3 ayun_celana(vec3 s, vec3 diam) {
	float sisi = diam.x > 0.0 ? 1.0 : -1.0;
	int i = diam.x > 0.0 ? 0 : 2;
	vec3 l = vec3(sisi, 0.0, 0.0);
	vec3 u = vec3(0.0, 0.0, 1.0);
	if (paha[0].w > 0.5) {
		vec3 d = normalize(paha[i + 1].xyz - paha[i].xyz);
		l = paha[4 + i / 2].xyz * sisi;
		l = normalize(l - d * dot(l, d));
		u = cross(d, l) * sisi;
	}
	vec2 e = normalize(vec2((diam.x * sisi - 0.0965) * 1.0, (diam.y - 0.895) * 0.0505 + diam.z) + 0.00001);
	vec3 luar = l * e.x + u * e.y;
	return s - luar * min(dot(s, luar) + 0.003, 0.0);
}

// Celana di balik ujung kaus ditahan di sebelah dalam bidang yang sama, jadi sudutnya tidak mengintip di atas kaus.
void tahan_celana(inout vec3 v, vec3 diam) {
	float b = smoothstep(0.78, 0.85, diam.y) * step(0.5, paha[0].w);
	if (b <= 0.0) {
		return;
	}
	int i = diam.x > 0.0 ? 0 : 2;
	float muka = diam.z > 0.012 ? 1.0 : -1.0;
	vec3 d = normalize(paha[i + 1].xyz - paha[i].xyz);
	vec3 l = paha[4 + i / 2].xyz * (i == 0 ? 1.0 : -1.0);
	vec3 u = normalize(cross(d, paha[4 + i / 2].xyz)) * muka;
	vec3 r = v - paha[i].xyz;
	float s = dot(r, l);
	float lebar = s > 0.0 ? 0.102 : 0.160;
	float batas = (muka > 0.0 ? 0.114 : 0.104) * sqrt(max(1.0 - s * s / (lebar * lebar), 0.0)) * sqrt(clamp(1.0 + dot(r, d) / 0.13, 0.0, 1.0));
	v -= u * max(dot(r, u) - batas, 0.0) * b;
	// yang menyembul ke samping juga ditarik masuk, mengikuti lengkung yang sama
	float m = clamp(dot(v - paha[i].xyz, u) / 0.118, 0.0, 1.0);
	float pinggir = 0.092 * sqrt(1.0 - m * m) * sqrt(clamp(1.0 + dot(r, d) / 0.13, 0.0, 1.0));
	v -= l * max(s - pinggir, 0.0) * b * smoothstep(0.0, 0.06, dot(r, d) + 0.10);
}
