shader_type spatial;
// Jaring gawang dan kawat harmonika. Benangnya dihitung dari UV (meter), jadi tetap halus dari jauh dan tidak berkedip.
// COLOR.r = seberapa bebas titik itu bergerak (0 di tiang). Pusat dan umur benturan diisi field.gd saat bola masuk.
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;
#include "res://shaders/warna.gdshaderinc"

uniform vec3 warna : source_color = vec3(0.9);
uniform float mata = 0.12;           // lebar satu mata jaring, meter
uniform float tebal = 0.0045;
uniform bool silang = false;         // kawat harmonika: mata berbentuk wajik
uniform float robek = 0.0;
uniform vec3 pusat = vec3(0.0);
uniform vec3 dorong = vec3(0.0);
uniform float umur = 9.0;
varying vec3 dunia;

void vertex() {
	dunia = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = distance(dunia, pusat);
	float ayun = exp(-umur * 2.6) * cos(umur * 11.0 - r * 2.2);
	VERTEX += dorong * COLOR.r * exp(-r * r * 1.3) * ayun;
	VERTEX += vec3(1.0, 0.0, 0.6) * COLOR.r * 0.012 * sin(TIME * 1.7 + dunia.z * 2.3 + dunia.y * 3.1);
}

void fragment() {
	vec2 u = silang ? vec2(UV.x + UV.y, UV.x - UV.y) * 0.7071 : UV;
	vec2 px = fwidth(u) + 1e-5;
	vec2 d = abs(fract(u / mata + 0.5) - 0.5) * mata;
	// benang lebih tipis dari satu piksel: digambar selebar piksel dengan pekat sebanding
	vec2 w = max(vec2(tebal), px * 0.6);
	vec2 g = (1.0 - smoothstep(w - px * 0.5, w + px * 0.5, d)) * (tebal / w);
	float a = 1.0 - (1.0 - g.x) * (1.0 - g.y);
	a = clamp(a * 1.35, 0.0, 1.0);
	if (robek > 0.0) {
		vec2 l1 = (UV - vec2(0.9, 0.7)) * vec2(1.0, 1.6);
		vec2 l2 = (UV - vec2(2.3, 1.35)) * vec2(1.5, 1.0);
		a *= smoothstep(0.02, 0.05, min(length(l1), length(l2)) - 0.10 * robek - 0.03 * sin(atan(l1.y, l1.x) * 5.0));
	}
	ALBEDO = lurus(warna);
	ALPHA = a;
	ALBEDO = balik(ALBEDO);
}
