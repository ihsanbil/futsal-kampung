shader_type spatial;
// Kain jersey, celana, kaus kaki. Lipatan dari peta normal pahatan (kain_n), anyaman dari kain.png.
// Motif digambar dari posisi istirahat titik: UV2 = x,y ; COLOR.r = z. COLOR.g bayangan sudut, COLOR.b seberapa bebas kain berkibar.
render_mode cull_disabled;
#include "res://shaders/warna.gdshaderinc"
#include "res://shaders/kain.gdshaderinc"
#include "res://shaders/cetak.gdshaderinc"

uniform sampler2D kain : filter_linear_mipmap, repeat_enable;   // r lipatan, g anyaman, b lipatan lembut
uniform sampler2D lipatan : hint_normal, filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(0.8, 0.1, 0.15);
uniform vec3 aksen : source_color = vec3(1.0, 0.8, 0.2);
uniform int bagian = 0;   // 0 jersey, 1 celana, 2 kaus kaki, 3 perlengkapan (COLOR.a = pola)
uniform int motif = 0;    // 0 polos, 1 garis tegak, 2 selempang, 3 belah dua, 4 garis dada, 5 rompi, 6 gelombang, 7 geometris, 8 loreng, 9 garis cepat ; celana dan kaus kaki: 0 bergaris, 1 polos, 2 bercincin ; perlengkapan: 1 lutut, 2 sarung tangan, 3 perban, 4 bandana, 5 sandal, 6 handuk
uniform float kilap = 0.0;          // 0 kain biasa, 1 mengilap
uniform vec4 ayun = vec4(0.0);     // xyz kain tertinggal dari badan (ruang model), w deras angin; bahannya milik satu pemain

varying vec3 diam;

void vertex() {
	diam = vec3(UV2.x, UV2.y, (COLOR.r - 0.5) * 0.4);
	float bebas = COLOR.b * COLOR.b;
	if (motif == 5 && bagian == 0) {
		float rompi = selapis_rompi(diam.x, COLOR.a);
		VERTEX += NORMAL * rompi * (0.010 + 0.022 * bebas);
		bebas *= 1.0 + 1.1 * rompi;
	}
	if (bagian == 1) {
		VERTEX -= NORMAL * pinggang_celana(diam.y);
		tahan_celana(VERTEX, CUSTOM0.xyz);
	}
	if (bagian == 0) {
		VERTEX += ayun.xyz * bebas;      // berayun dulu, baru didorong paha; terbalik, ayunannya memasukkan kaus ke celana lagi
		dorong_paha(VERTEX, NORMAL, CUSTOM0.xyz);
	} else {
		VERTEX += bagian == 1 ? ayun_celana(ayun.xyz * bebas, CUSTOM0.xyz) : ayun.xyz * bebas;
	}
	// kibaran selalu ke arah luar tiap lapis, jadi lipatan dalam kelim tidak pernah menyeberang ke luar
	VERTEX += NORMAL * bebas * ayun.w * 0.016 * (0.5 + 0.5 * sin(TIME * 23.0 + diam.y * 34.0 + diam.x * 21.0 + diam.z * 17.0));
}

void fragment() {
	vec3 c = warna_kain(lurus(warna), lurus(aksen), bagian, motif, diam, COLOR.a);
	if (bagian == 0) {
		c = cetak_kain(c, diam);
	}
	if (bagian == 0 && motif != 5) {      // jahitan ganda di ujung kaus
		c *= 1.0 - 0.22 * (tepi(diam.y, 0.9525) * tepi(0.9505, diam.y) + tepi(diam.y, 0.9575) * tepi(0.9555, diam.y));
	}
	vec2 uv = vec2(diam.x + diam.z * 0.8 * sign(diam.x), diam.y) * 14.0;
	c *= 0.93 + 0.14 * texture(kain, uv).g;
	if (bagian == 2) {
		c *= 0.88 + 0.12 * smoothstep(-0.6, 0.6, sin(atan(diam.x - sign(diam.x) * 0.13, diam.z + 0.03) * 40.0));      // rajutan
	} else if (bagian < 2) {
		vec3 n = texture(lipatan, UV).rgb;
		NORMAL_MAP = n;
		NORMAL_MAP_DEPTH = 1.0;
		c *= clamp(1.0 - 1.1 * length(n.xy - 0.5), 0.7, 1.0);      // lekuk lipatan lebih gelap
	}
	if (!FRONT_FACING) {
		c *= 0.4;
	}
	ALBEDO = c;
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = bagian == 3 && (motif == 2 || motif == 5) ? 0.5 : mix(0.72, 0.5, kilap);
	SPECULAR = 0.3 + 0.08 * kilap;
	ALBEDO = balik(ALBEDO);
}

#define KULIT false
#define TIPIS 0.0
#include "res://shaders/cahaya.gdshaderinc"
