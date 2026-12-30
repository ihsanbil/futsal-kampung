shader_type spatial;
// Padi dan rumput: puluhan ribu helai yang saling menutupi, jadi semua hitungannya di titik, bukan di piksel.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/warna.gdshaderinc"

uniform float angin = 1.0;
varying vec3 warna;
varying vec3 atas;

void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// angin lewat sebagai gelombang pelan, ujung helainya paling banyak bergoyang
	float g = sin(TIME * 1.5 - p.x * 0.23 + p.z * 0.11) * 0.6 + sin(TIME * 3.1 + p.x * 0.9 + p.z * 1.3) * 0.25 + 0.35;
	float t = clamp(p.y, 0.0, 1.0);
	VERTEX += (vec3(0.93, 0.0, -0.37) * m) / dot(m[0], m[0]) * (g * t * t * 0.32 * angin);
	vec3 c = COLOR.rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.86) * 0.86;
	float kaki = clamp(1.0 - p.y / 0.55, 0.0, 1.0);
	warna = mix(c, vec3(0.13, 0.105, 0.05), kaki * kaki * 0.62) * (1.0 + 0.10 * g * t);
	// arah helai ditarik ke atas supaya rumpunnya terang merata, tidak belang gelap di sisi yang membelakangi matahari
	atas = (VIEW_MATRIX * vec4(normalize(m * NORMAL * 0.16 + vec3(0.0, 1.0, 0.0)), 0.0)).xyz;
}

void fragment() {
	ALBEDO = balik(warna);
	NORMAL = normalize(atas);
	ROUGHNESS = 1.0;
}
