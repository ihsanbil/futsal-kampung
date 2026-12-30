shader_type spatial;
// Satu pemain satu permukaan, untuk kamera laga: kulit, seragam, sepatu, dan mata digambar sekaligus (lihat rupa.gd _gabung).
// CUSTOM0 = nomor bahan, lalu letak kain saat diam. Rumus warnanya sama dengan kain, kulit, dan polos; yang tidak terlihat dari jauh ditinggalkan.
render_mode cull_disabled;
#include "res://shaders/warna.gdshaderinc"
#include "res://shaders/kain.gdshaderinc"
#include "res://shaders/cetak.gdshaderinc"

uniform sampler2D lipatan : hint_normal, filter_linear_mipmap;
uniform sampler2D kulit_a : source_color, filter_linear_mipmap;
uniform sampler2D kulit_b : source_color, filter_linear_mipmap;
uniform sampler2D jambang : filter_linear_mipmap;      // kepala baru: empat gambar dalam satu (kulit terang, kulit gelap, kumis-jenggot-cambang, alis-cepak)
uniform sampler2D alis : filter_linear_mipmap;
uniform sampler2D sepatu : source_color, filter_linear_mipmap;
uniform sampler2D mata : source_color, filter_linear_mipmap;
uniform vec4 warna[16] : source_color;      // kulit: rona
uniform vec4 aksen[16] : source_color;
uniform vec4 bahan[16];                     // jenis (0 kulit, 1 kain, 2 sepatu, 3 mata, 4 kain polos warga, 5 kepala baru), bagian (kulit: jambang), motif (kulit: tebal alis), nada kulit atau kilap kain; sepatu: jenis, pola
uniform vec4 ayun = vec4(0.0);

varying vec3 diam;
varying flat float nomor;
varying flat vec4 ciri;
varying float tipis;

// Satu dari empat gambar kepala; ruang warnanya selalu sRGB karena sampelnya juga dipakai sebagai masker biasa.
vec3 petak(vec2 uv, vec2 pojok) {
	vec3 c = texture(jambang, (clamp(uv, 0.004, 0.996) + pojok) * 0.5).rgb;
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

void vertex() {
	nomor = CUSTOM0.x;
	ciri = bahan[int(nomor + 0.5)];
	diam = vec3(UV2.x, UV2.y, (COLOR.r - 0.5) * 0.4);
	tipis = COLOR.g;
	if (ciri.x > 0.5 && ciri.x < 1.5) {
		float bebas = COLOR.b * COLOR.b;
		if (abs(ciri.z - 5.0) < 0.5 && ciri.y < 0.5) {
			float rompi = selapis_rompi(diam.x, COLOR.a);
			VERTEX += NORMAL * rompi * (0.010 + 0.022 * bebas);
			bebas *= 1.0 + 1.1 * rompi;
		} else if (abs(ciri.y - 1.0) < 0.5) {
			VERTEX -= NORMAL * pinggang_celana(diam.y);
			tahan_celana(VERTEX, CUSTOM0.yzw);
		}
		VERTEX += ayun.xyz * bebas;      // berayun dulu, baru didorong paha
		if (ciri.y < 0.5) {
			dorong_paha(VERTEX, NORMAL, CUSTOM0.yzw);
		}
	}
}

void fragment() {
	int i = int(nomor + 0.5);
	int jenis = int(ciri.x + 0.5);
	vec3 w = lurus4(warna[i]).rgb;
	vec3 c;
	SPECULAR = 0.3;
	AO_LIGHT_AFFECT = 0.3;
	if (jenis == 1) {
		int bagian = int(ciri.y + 0.5);
		c = warna_kain(w, lurus4(aksen[i]).rgb, bagian, int(ciri.z + 0.5), diam, COLOR.a);
		if (bagian == 0) {
			c = cetak_kain(c, diam);
		}
		if (bagian < 2) {
			vec3 n = texture(lipatan, UV).rgb;
			NORMAL_MAP = n;
			NORMAL_MAP_DEPTH = 1.0;
			c *= clamp(1.0 - 1.1 * length(n.xy - 0.5), 0.7, 1.0);
		} else if (bagian == 2) {
			c *= 0.94;
		}
		if (!FRONT_FACING) {
			c *= 0.4;
		}
		AO = COLOR.g;
		ROUGHNESS = mix(0.72, 0.5, ciri.w);
	} else if (jenis == 0) {
		c = mix(lurus4(texture(kulit_a, UV)).rgb, lurus4(texture(kulit_b, UV)).rgb, ciri.w) * w;
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.92);
		if (ciri.y > 0.0) {      // kumis, jenggot, cambang: tiga angka 0-9 dalam satu bilangan
			vec3 b = vec3(floor(ciri.y / 100.0), floor(mod(ciri.y, 100.0) / 10.0), mod(ciri.y, 10.0)) / 9.0;
			c = mix(c, lurus4(aksen[i]).rgb * 0.8, clamp(dot(texture(jambang, UV).rgb, b), 0.0, 1.0));
		}
		c = mix(c, lurus4(aksen[i]).rgb * 0.8, texture(alis, UV).r * ciri.z);
		AO = COLOR.r;
		ROUGHNESS = mix(0.62, 0.36, clamp(COLOR.b * 0.8 + 0.175, 0.0, 1.0));
		SPECULAR = 0.42;
		float tepi = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		EMISSION = c * tepi * COLOR.r * vec3(0.30, 0.34, 0.40);
	} else if (jenis == 5) {
		c = mix(petak(UV, vec2(0.0)), petak(UV, vec2(1.0, 0.0)), ciri.w) * w;
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.92);
		vec3 b = vec3(floor(ciri.y / 100.0), floor(mod(ciri.y, 100.0) / 10.0), mod(ciri.y, 10.0)) / 9.0;
		vec3 a = petak(UV, vec2(1.0));
		vec3 h = petak(UV, vec2(0.0, 1.0)) * b;
		float rambut = clamp(max(max(h.r, max(h.g, h.b)), max(a.g, a.r + a.b * ciri.z * 0.8)), 0.0, 1.0);
		c = mix(c, lurus4(aksen[i]).rgb * 0.8, rambut * 0.96);
		AO = COLOR.r;
		ROUGHNESS = mix(mix(0.62, 0.40, clamp(COLOR.b * 0.8 + 0.175, 0.0, 1.0)), 0.78, rambut);
		SPECULAR = 0.42 - 0.26 * rambut;
		float tepi = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		EMISSION = c * tepi * COLOR.r * vec3(0.30, 0.34, 0.40);
	} else if (jenis == 2) {
		c = lurus4(texture(sepatu, UV)).rgb;
		float t = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(vec3(t) * 1.1, pola_sepatu(w, lurus4(aksen[i]).rgb, int(ciri.y + 0.5), UV) * clamp(t * 1.75, 0.0, 1.15), smoothstep(0.12, 0.3, t));
		AO = COLOR.r;
		ROUGHNESS = 0.42;
		SPECULAR = 0.45;
	} else if (jenis == 4) {
		c = w * (FRONT_FACING ? 1.0 : 0.4);
		ROUGHNESS = 0.92;
	} else {
		c = lurus4(texture(mata, UV)).rgb * 0.62;
		ROUGHNESS = 0.2;
	}
	ALBEDO = balik(c);
	EMISSION = balik(EMISSION);
}

#define KULIT (ciri.x < 0.5 || ciri.x > 4.5)
#define TIPIS tipis
#include "res://shaders/cahaya.gdshaderinc"
