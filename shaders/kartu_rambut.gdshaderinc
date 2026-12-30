// Rambut dari kartu helai (rupa.gd KEPALA): tiap kartu selebar satu gumpal, akarnya di atas gambar dan ujungnya di bawah.
// Dipakai dua kali: rambut_kartu menggambar bagian yang padat, rambut_tepi menyusulkan helai halus di pinggirnya, jadi tepinya
// lembut tanpa bergerigi. Gambar: r terang helai, a tutupan. Warna titik: r terbuka ke langit.
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D peta : filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(0.05, 0.04, 0.035);
uniform vec4 ayun = vec4(0.0);      // ujung rambut tertinggal dari kepala (ruang kepala)

varying vec3 serat;
varying vec2 sinar;

void vertex() {
	float ujung = UV.y * UV.y * smoothstep(0.02, 0.10, length(VERTEX - vec3(0.0, 1.66, 0.0)) - 0.03);
	VERTEX += ayun.xyz * ujung + NORMAL * ayun.w * ujung * 0.005 * sin(TIME * 17.0 + VERTEX.x * 60.0 + VERTEX.y * 40.0);
}

void fragment() {
	vec4 g = texture(peta, UV);
	vec2 px = max(abs(dFdx(UV)), abs(dFdy(UV))) * vec2(textureSize(peta, 0));
	float a = IN_SHADOW_PASS ? g.a * 0.8 : g.a * (1.0 + 0.55 * clamp(log2(max(max(px.x, px.y), 1.0)), 0.0, 3.0));      // gambar kecil dari jauh tidak boleh menipis
	vec3 n = NORMAL;
	serat = normalize(BINORMAL + n * (g.r - 0.5) * 0.45);
	vec3 dasar = lurus(warna) * 1.2 + vec3(0.006, 0.0052, 0.005);
	float cerah = smoothstep(0.03, 0.22, dot(dasar, vec3(0.3, 0.6, 0.1)));      // rambut terang dan uban: bedanya antarhelai lebih kecil
	ALBEDO = dasar * mix(mix(0.35, 0.62, cerah), mix(2.0, 1.05, cerah), g.r) * mix(mix(0.45, 0.6, cerah), 1.0, COLOR.r);
	sinar = vec2(0.11 * smoothstep(0.30, 0.9, g.r), 0.9 * g.r) * COLOR.r * (1.0 - 0.75 * cerah);
	vec3 atas = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float sl = sqrt(max(1.0 - pow(dot(serat, normalize(atas + VIEW)), 2.0), 0.0));
	float buka = clamp(dot(n, atas) * 0.6 + 0.4, 0.0, 1.0) * COLOR.r;
	EMISSION = (vec3(0.050, 0.053, 0.060) + dasar * 0.9 * (1.0 - cerah)) * buka * pow(sl, 7.0) * (0.2 + 1.1 * g.r);
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
#ifdef TEPI
	if (a > 0.62) {
		discard;
	}
	ALPHA = clamp(a * 1.25, 0.0, 1.0);
#else
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.55;
#endif
	ALBEDO = balik(ALBEDO);
	EMISSION = balik(EMISSION);
}

float kilap(vec3 t, vec3 h, float tajam) {
	float d = dot(t, h);
	return smoothstep(-1.0, 0.0, d) * pow(max(1.0 - d * d, 0.0), tajam * 0.5);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float bungkus = clamp((nl + 0.25) / 1.5625, 0.0, 1.0);      // cahaya merembes sedikit melewati batas bayangan
	DIFFUSE_LIGHT += bungkus * ATTENUATION * LIGHT_COLOR / PI;
	{
		vec3 h = normalize(LIGHT + VIEW);
		float muka = clamp(nl * 1.4 + 0.25, 0.0, 1.0) * ATTENUATION;
		vec3 t1 = normalize(serat + NORMAL * 0.10);
		vec3 t2 = normalize(serat - NORMAL * 0.14);
		SPECULAR_LIGHT += (vec3(sinar.x) * kilap(t1, h, 90.0) + ALBEDO * sinar.y * kilap(t2, h, 22.0)) * muka * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
