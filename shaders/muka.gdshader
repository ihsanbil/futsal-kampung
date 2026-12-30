shader_type spatial;
// Kepala pemain yang bertekstur sendiri (rupa.gd KEPALA). Rumus kulitnya sama dengan kulit.gdshader supaya leher menyatu dengan badan;
// bedanya rambut cepak, alis, kumis, dan jenggot dilukis per helai di atasnya, dan bibir lebih basah.
// Warna titik: r bayangan sudut, g tipisnya daging, b minyak.
render_mode specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D terang : source_color, filter_linear_mipmap;
uniform sampler2D gelap : source_color, filter_linear_mipmap;
uniform sampler2D pori : hint_normal, filter_linear_mipmap;
uniform sampler2D bulu_muka : filter_linear_mipmap;      // r kumis, g jenggot, b cambang, a cepak
uniform sampler2D alis : filter_linear_mipmap;           // r alis, g bibir, b tambahan untuk alis tebal
uniform float nada = 0.4;        // 0 terang, 1 gelap
uniform vec3 rona : source_color = vec3(1.0);
uniform float keringat = 0.35;
uniform float tebal = 0.0;
uniform vec3 bulu = vec3(0.0);
uniform vec3 warna_bulu : source_color = vec3(0.05, 0.04, 0.035);
uniform float darah = 0.0;       // Jelajah Kampung: 0 bersih, 0.5 hidung, 1 hidung, bibir, dan pelipis

varying float tipis;

// Darah yang turun di muka; di gambar ini arah ke dagu adalah y yang membesar.
float alur(vec2 q, vec2 p, float panjang, float lebar) {
	float t = clamp((q.y - p.y) / panjang, 0.0, 1.0);
	float l = lebar * (1.0 - 0.45 * t + 0.35 * smoothstep(0.8, 1.0, t));
	float d = length(vec2(q.x - p.x - 0.0016 * sin(q.y * 240.0), q.y - p.y - panjang * t));
	return 1.0 - smoothstep(l * 0.7, l, d);
}

void vertex() {
	tipis = COLOR.g;
}

void fragment() {
	vec3 c = mix(lurus4(texture(terang, UV)).rgb, lurus4(texture(gelap, UV)).rgb, nada) * lurus(rona);
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.92);
	vec4 b = texture(bulu_muka, UV);
	vec4 a = texture(alis, UV);
	// Cukuran tipis memudar di tepinya (diambil dari gambar yang sama, versi buram); kumis dan jenggot tebal tetap tegas.
	vec3 pudar = mix(smoothstep(vec3(0.30), vec3(0.95), textureLod(bulu_muka, UV, 5.5).rgb), vec3(1.0), smoothstep(vec3(0.45), vec3(0.75), bulu));
	vec3 h = b.rgb * bulu * pudar;      // yang bertumpuk tidak dijumlah, supaya tidak ada garis gelap di dagu
	float rambut = clamp(max(max(h.r, max(h.g, h.b)), max(b.a, a.r + a.b * tebal * 0.8)), 0.0, 1.0);
	c = mix(c, lurus(warna_bulu) * 0.8, rambut * 0.96);
	float luka = 0.0;
	if (darah > 0.0) {
		luka = alur(UV, vec2(0.534, 0.513), 0.050 * min(darah * 1.6, 1.0), 0.0052) * step(0.1, darah);
		luka = max(luka, alur(UV, vec2(0.440, 0.596), 0.062 * clamp(darah * 2.0 - 0.8, 0.0, 1.0), 0.0050) * step(0.4, darah));
		luka = max(luka, alur(UV, vec2(0.672, 0.230), 0.085 * clamp(darah * 3.0 - 2.0, 0.0, 1.0), 0.0048) * step(0.7, darah));
		c = mix(c, vec3(0.20, 0.006, 0.008), luka * 0.93);
	}
	ALBEDO = c;
	float basah = clamp(COLOR.b * 0.8 + keringat * 0.5, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.66, 0.42, basah), 0.78, rambut);
	ROUGHNESS = mix(ROUGHNESS, 0.40, a.g * (1.0 - rambut));
	ROUGHNESS = mix(ROUGHNESS, 0.22, luka);
	SPECULAR = 0.36 - 0.22 * rambut;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.25;
	// tepi menangkap cahaya langit, memisahkan badan dari latar
	float tepi = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = c * tepi * COLOR.r * vec3(0.30, 0.34, 0.40);
	NORMAL = berpori(NORMAL, TANGENT, texture(pori, UV).rg, 0.8);
	ALBEDO = balik(ALBEDO);
	EMISSION = balik(EMISSION);
}

#define KULIT true
#define TIPIS tipis
#include "res://shaders/cahaya.gdshaderinc"
