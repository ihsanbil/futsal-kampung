shader_type spatial;
// Lapangan semen kampung di luar ruangan. Lapis dari bawah ke atas: semen berpori, tambalan, retakan, kelupasan,
// cat garis yang pudar, noda dan karet ban, lumut, tanah pinggir, lalu air genangan.
// Semua lapis digambar per piksel dari posisi dunia, jadi garis tetap tajam dan tidak perlu UV.
// Tekstur dari tools/bikin_retak.py. Parameter bisa diubah langsung di Inspector saat permainan jalan.
render_mode specular_schlick_ggx, diffuse_burley;
#include "res://shaders/warna.gdshaderinc"

group_uniforms permukaan;
uniform vec3 warna_semen : source_color = vec3(0.735, 0.715, 0.675);
uniform vec3 warna_tambalan : source_color = vec3(0.50, 0.49, 0.47);
uniform vec3 warna_tanah : source_color = vec3(0.53, 0.445, 0.335);
uniform vec3 warna_cat : source_color = vec3(0.86, 0.62, 0.13);
uniform float geser_kasar : hint_range(-0.5, 0.5) = 0.0;       // roughness bias: kurang = lebih mengilap
uniform float kuat_normal : hint_range(0.0, 2.0) = 1.0;
group_uniforms kerusakan;
uniform float kuat_retak : hint_range(0.0, 1.5) = 0.9;         // crack intensity
uniform float kelupasan : hint_range(0.0, 1.0) = 0.75;
uniform float cat_aus : hint_range(0.0, 1.0) = 0.42;           // paint wear: 0 cat baru, 1 hampir hilang
uniform float karet : hint_range(0.0, 1.0) = 0.55;             // jejak ban dan sol sepatu
uniform float lumut : hint_range(0.0, 1.0) = 0.8;
group_uniforms interlok;                                       // kandang klub sendiri: petak karet yang saling mengunci
uniform float interlok = 0.0;
uniform vec3 petak_dalam : source_color = vec3(0.15, 0.40, 0.55);
uniform vec3 petak_luar : source_color = vec3(0.11, 0.25, 0.39);
group_uniforms air;
uniform float genangan : hint_range(0.0, 1.0) = 0.42;          // puddle depth: tinggi muka air
uniform float tepi_air : hint_range(0.01, 0.4) = 0.10;         // lebar peralihan basah
uniform float riak : hint_range(0.0, 1.0) = 0.25;
uniform vec3 siluet : source_color = vec3(0.16, 0.11, 0.075);  // rumah dan pohon yang terpantul
uniform float terang_langit : hint_range(0.0, 3.0) = 1.0;
uniform float sorot : hint_range(0.0, 1.0) = 0.0;               // malam: lampu tiang tampak di genangan
uniform vec3 lampu[4];
group_uniforms tekstur;
uniform sampler2D halus_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D halus_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D retak : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D retak_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D peta : filter_linear_mipmap, repeat_disable;
uniform sampler2D langit : source_color, filter_linear_mipmap, repeat_enable;

varying vec2 p;
varying vec2 lereng;      // kemiringan tanah

float garis_di(float d, float w) {
	float a = fwidth(d) * 0.8 + 0.001;
	return 1.0 - smoothstep(w - a, w + a, abs(d));
}

float garis_lapangan(float di) {
	const float w = 0.045;
	vec2 b = abs(p) - vec2(20.0, 10.0);
	vec2 q = vec2(20.0 - abs(p.x), max(0.0, abs(p.y) - 1.58));
	float l = garis_di(max(b.x, b.y), w);
	l = max(l, garis_di(p.x, w) * di);
	l = max(l, garis_di(length(p) - 3.0, w));
	l = max(l, garis_di(length(q) - 6.0, w) * di);
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(p)));
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(vec2(abs(p.x) - 14.0, p.y))));
	return max(l, 1.0 - smoothstep(0.1, 0.13, length(vec2(abs(p.x) - 10.0, p.y))));
}

// Sama dengan Medan.tinggi() di scripts/medan.gd.
float tinggi(vec2 q) {
	float h = sin(0.83 * q.x + 1.3) * cos(0.97 * q.y - 0.4) * 0.6 + sin(1.9 * q.x - 0.7 * q.y) * 0.25 + sin(0.45 * q.x + 1.6 * q.y + 2.0) * 0.15;
	return h * 0.022 * (1.0 - smoothstep(20.0, 22.5, abs(q.x))) * (1.0 - smoothstep(10.5, 12.5, abs(q.y)));
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y += tinggi(p);
	lereng = vec2(tinggi(p - vec2(0.1, 0.0)) - tinggi(p + vec2(0.1, 0.0)), tinggi(p - vec2(0.0, 0.1)) - tinggi(p + vec2(0.0, 0.1))) / 0.2;
}

void fragment() {
	vec4 pt = texture(peta, p / vec2(48.0, 28.0) + 0.5);
	vec2 luar_peta = step(abs(p), vec2(24.0, 14.0));
	pt *= luar_peta.x * luar_peta.y;
	vec4 rt = texture(retak, p / 11.0);
	// semen halus dibaca dua kali dengan ukuran dan arah berbeda supaya ulangannya tidak terlihat
	vec3 h1 = lurus4(texture(halus_a, p / 2.6)).rgb;
	vec3 h2 = lurus4(texture(halus_a, p.yx / 6.7 + 0.37)).rgb;
	vec4 n1 = texture(halus_n, p / 2.6);
	vec3 semen = mix(vec3(1.0), h1 * h2 * 4.67, 0.6);                               // abu 0.5 (sRGB) menjadi pengali 1 tiap lapis
	float noda = rt.b;

	// semen dan tanah di luarnya, dengan batas yang digerogoti
	float tepi = max(abs(p.x) - 20.6, abs(p.y) - 10.6) + (rt.b - 0.5) * 0.9 + (n1.b - 0.8) * 1.2;
	float tanah = smoothstep(-0.03, 0.05, tepi);
	float debu = smoothstep(-1.6, 0.1, tepi) * smoothstep(0.35, 0.75, rt.b * 0.6 + rt.a * 0.5);

	vec3 c = lurus(warna_semen) * semen * (0.86 + 0.28 * noda);
	float kasar = n1.b;
	float rongga = n1.a;
	// tambalan: adukan lebih baru, lebih halus dan dingin, dengan sambungan gelap di tepinya
	float tb = pt.a;
	c = mix(c, lurus(warna_tambalan) * mix(vec3(1.0), semen, 0.55), tb);
	c *= 1.0 - 0.45 * smoothstep(0.10, 0.4, tb) * smoothstep(0.72, 0.42, tb);
	kasar -= 0.10 * tb;
	// kelupasan memperlihatkan kerikil di bawah kulit semen
	float kl = rt.g * kelupasan * (1.0 - tb);
	c = mix(c, c * vec3(0.70, 0.655, 0.60) * (0.55 + 0.75 * h1.g / 0.214), kl);
	kasar += 0.08 * kl;
	// cat garis: hilang lebih dulu di butir yang menonjol, di retakan, dan di kelupasan
	float di = step(abs(p.x), 20.0) * step(abs(p.y), 10.0);
	float cat = garis_lapangan(di);
	float sisa = smoothstep(cat_aus - 0.10, cat_aus + 0.14, rt.a * 0.62 + (1.0 - rongga) * 0.10 + (1.0 - h1.g) * 0.30);
	cat *= sisa * (1.0 - kl * 0.9) * (1.0 - tb * 0.75);
	c = mix(c, lurus(warna_cat) * (0.80 + 0.45 * h1.g / 0.214 * 0.4), cat * 0.93);
	kasar = mix(kasar, 0.62, cat * 0.7);
	// retakan
	float rk = clamp(pow(rt.r, 0.6) * 1.35 * kuat_retak * (1.0 - tb * 0.8), 0.0, 1.0) * (1.0 - tanah);
	c = mix(c, vec3(0.035, 0.027, 0.02), rk * 0.88);
	rongga *= 1.0 - 0.6 * rk;
	// karet dan noda oli
	c *= 1.0 - 0.62 * pt.b * karet;
	kasar -= 0.12 * pt.b * karet;
	// lumut: tumbuh di pinggir lembap dan di dalam retakan dekat situ
	float lm = clamp(pt.g * lumut * (0.75 + rk * 2.0), 0.0, 1.0) * smoothstep(0.75, 0.35, h1.g + 0.25);
	c = mix(c, vec3(0.085, 0.105, 0.03) * (0.5 + 2.6 * h1.g), lm * 0.85);
	kasar = mix(kasar, 0.97, lm);
	// tanah dan rumput tipis di luar semen, debunya terbawa masuk
	if (max(tanah, debu) > 0.001) {
		vec3 tn = lurus(warna_tanah) * semen * (0.72 + 0.55 * noda);
		float rumput = smoothstep(0.50, 0.66, rt.b * 0.5 + rt.a * 0.5) * smoothstep(0.3, 2.4, tepi);
		rumput = max(rumput, smoothstep(0.34, 0.50, rt.b * 0.5 + rt.a * 0.5) * smoothstep(-66.0, -72.0, p.y));      // sekitar sawah lebih hijau
		tn = mix(tn, vec3(0.115, 0.13, 0.035) * (0.4 + 3.0 * h1.g), rumput * 0.8);
		c = mix(c, tn, max(tanah, debu * 0.35));
		kasar = mix(kasar, 0.96, max(tanah, debu * 0.5));
	}

	vec2 lk = vec2(0.0);      // miring tepi petak
	if (interlok > 0.5) {
		float ti = max(abs(p.x) - 22.2, abs(p.y) - 11.7);
		float aa = fwidth(ti) + 0.001;
		float ada = smoothstep(aa, -aa, ti);
		if (ada > 0.0) {
			const float U = 0.305;
			vec2 q = p / U;
			vec2 f = fract(q) - 0.5;
			vec2 kaki = fwidth(q);
			float jauh = smoothstep(0.05, 0.22, max(kaki.x, kaki.y));                         // dari jauh kisinya melebur, tidak berkedip
			vec2 s = smoothstep(vec2(0.5) - 0.018 - kaki, vec2(0.5) - 0.006, abs(f));
			float sela = max(s.x, s.y) * (1.0 - jauh);
			vec2 g = abs(fract(q * 6.0) - 0.5);                                              // lubang kecil di tiap petak
			float lubang = smoothstep(0.30, 0.22, max(g.x, g.y)) * (1.0 - smoothstep(0.03, 0.11, max(kaki.x, kaki.y)));
			float acak = fract(sin(dot(floor(q), vec2(12.9898, 78.233))) * 43758.5453);
			vec2 dq = vec2(20.0 - abs(p.x), max(0.0, abs(p.y) - 1.58));
			float kotak = di * smoothstep(6.0 + aa, 6.0 - aa, length(dq));
			vec3 w = mix(lurus(petak_luar), lurus(petak_dalam), di * (1.0 - kotak * 0.75));
			w *= 0.95 + 0.10 * acak;
			w *= 1.0 - 0.10 * pt.b;                                                           // bekas sol tipis
			w = mix(w, vec3(0.80, 0.79, 0.74), garis_lapangan(di));
			w *= (1.0 - 0.42 * sela) * (1.0 - 0.34 * lubang) * mix(1.0, 0.94, jauh);
			c = mix(c, w, ada);
			kasar = mix(kasar, 0.52 + 0.2 * lubang + 0.05 * acak, ada);
			rongga = mix(rongga, 1.0 - 0.5 * max(sela, lubang), ada);
			n1.rg = mix(n1.rg, vec2(0.5), ada * 0.85);
			lk = sign(f) * s * 0.35 * (1.0 - jauh) * ada;
		}
	}

	// air: peta menyimpan tinggi cekungan; muka air naik turun lewat 'genangan'
	float muka = 1.0 - genangan;
	float dalam_air = pt.r - muka - (1.0 - n1.a) * 0.02;
	float lembap = smoothstep(-tepi_air * 1.8, 0.0, dalam_air) * step(0.001, genangan);
	float basah = smoothstep(0.0, tepi_air, dalam_air) * step(0.001, genangan);
	c *= mix(1.0, 0.50 + 0.14 * sorot, lembap);                // semen basah lebih gelap
	kasar = mix(kasar, 0.34, lembap * 0.8);

	// normal: butir halus + retakan, lalu rata di bawah muka air
	vec2 nx = (n1.rg - 0.5) * 2.0 * kuat_normal * (1.0 - 0.6 * cat) * (1.0 - 0.45 * tb);
	nx += (texture(retak_n, p / 11.0).rg - 0.5) * 2.0 * kuat_retak * (1.0 - tb) * (1.0 - tanah);
	nx = (nx + lk + lereng * 1.6) * (1.0 - basah);
	vec2 rk2 = vec2(0.0);
	if (basah > 0.003) rk2 = vec2(sin(p.x * 23.0 + TIME * 2.1) + sin(p.y * 31.0 - TIME * 1.7), cos(p.y * 27.0 + TIME * 1.9) + cos(p.x * 19.0 + TIME * 1.3)) * 0.006 * riak;
	vec3 nd = normalize(vec3(nx.x + rk2.x * basah, 1.0, nx.y + rk2.y * basah));
	NORMAL = normalize((VIEW_MATRIX * vec4(nd, 0.0)).xyz);

	ALBEDO = mix(c, c * 0.55, basah);
	ROUGHNESS = clamp(mix(kasar + geser_kasar, 0.05, basah), 0.04, 1.0);
	SPECULAR = mix(0.28, 0.5, max(lembap * 0.5, basah));
	AO = mix(rongga, 1.0, basah);
	AO_LIGHT_AFFECT = 0.3;
	if (basah > 0.003) {
		// cermin: arah pantul membaca foto langit; yang rendah mengenai rumah dan pohon
		vec3 v = normalize(vec3(p.x, 0.0, p.y) - CAMERA_POSITION_WORLD);
		vec3 r = reflect(v, nd);
		vec2 uvl = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
		vec3 lg = lurus4(textureLod(langit, uvl, 1.5)).rgb * terang_langit;
		float atap = 0.20 + 0.05 * sin(uvl.x * 61.0) + 0.035 * sin(uvl.x * 143.0 + 1.0) + 0.02 * step(0.5, fract(uvl.x * 17.0));
		lg = mix(lurus(siluet), lg, smoothstep(atap - 0.02, atap + 0.02, r.y));
		float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(-v, nd), 0.0, 1.0), 4.0);
		EMISSION = lg * mix(0.12, 1.0, fres) * basah;
		if (sorot > 0.0) {
			// jendela rumah yang menyala, memanjang ke bawah di air
			float sel = uvl.x * 46.0;
			float nyala = step(0.62, fract(sin(floor(sel) * 78.233) * 43758.5)) * smoothstep(0.5, 0.15, abs(fract(sel) - 0.5) * 1.6);
			vec3 kilau = vec3(1.0, 0.62, 0.28) * nyala * smoothstep(0.01, 0.09, r.y) * smoothstep(0.36, 0.14, r.y) * 0.22;
			for (int i = 0; i < 4; i++) {
				float s = max(dot(r, normalize(lampu[i] - vec3(p.x, 0.0, p.y))), 0.0);
				kilau += vec3(1.0, 0.90, 0.74) * (pow(s, 2200.0) * 5.0 + pow(s, 160.0) * 0.30 + pow(s, 14.0) * 0.035);
			}
			EMISSION += kilau * sorot * basah;
		}
	}
	ALBEDO = balik(ALBEDO);
	EMISSION = balik(EMISSION);
}
