shader_type spatial;
// Bayangan cermin pemain di lantai gedung yang mengilap. Badan yang sama dibalik ke bawah lantai, lalu kedalamannya dipindah
// tepat ke permukaan lantai: tertutup kaki dan bola di depannya, tetapi tidak tertutup lantainya sendiri. Jadi tidak perlu
// menggambar seluruh lapangan dua kali. Makin tinggi dari lantai makin pudar dan makin kabur, seperti di lantai sungguhan.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/warna.gdshaderinc"
#include "res://shaders/kain.gdshaderinc"

uniform vec4 warna[16] : source_color;
uniform vec4 aksen[16] : source_color;
uniform vec4 bahan[16];
uniform float kuat = 0.46;
uniform vec3 cahaya : source_color = vec3(0.8, 0.84, 0.9);

varying vec3 diam;
varying flat float nomor;
varying float tinggi;
varying float pola;
varying vec3 nw;
varying vec3 pw;

#include "res://shaders/cermin.gdshaderinc"

void vertex() {
	nomor = CUSTOM0.x;
	diam = vec3(UV2.x, UV2.y, (COLOR.r - 0.5) * 0.4);
	pola = COLOR.a;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tinggi = max(w.y, 0.0);
	nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz) * vec3(1.0, -1.0, 1.0);
	pw = balikkan(w);
	POSITION = di_lantai(pw, INV_VIEW_MATRIX[3].xyz, PROJECTION_MATRIX * VIEW_MATRIX);
}

void fragment() {
	int i = int(nomor + 0.5);
	vec4 ciri = bahan[i];
	int jenis = int(ciri.x + 0.5);
	vec3 w = lurus4(warna[i]).rgb;
	vec3 c = w * 0.3;
	if (jenis == 1) {
		c = warna_kain(w, lurus4(aksen[i]).rgb, int(ciri.y + 0.5), int(ciri.z + 0.5), diam, pola);
	} else if (jenis == 0 || jenis == 5) {
		c = mix(vec3(0.42, 0.22, 0.13), vec3(0.11, 0.05, 0.03), ciri.w) * w;
	}
	vec3 v = normalize(CAMERA_POSITION_WORLD - pw);
	float hadap = abs(dot(normalize(nw), v));
	// pantulan lebih kuat kalau lantai dilihat mendatar
	float datar = 0.25 + 0.75 * pow(1.0 - clamp(v.y, 0.0, 1.0), 2.0);
	float kabur = clamp(tinggi * 0.7, 0.05, 0.8);
	// dari bawah terlihat bagian dalam celana dan kaus: gelap
	ALBEDO = balik(c * lurus(cahaya) * (0.75 + 0.25 * nw.y * -1.0) * (FRONT_FACING ? 0.35 : 1.0));
	ALPHA = kuat * datar * exp(-tinggi * 1.15) * smoothstep(0.0, kabur, FRONT_FACING ? 1.0 : hadap);
}
