shader_type spatial;
// Rambut dan bulu mata. Rambut kepala: lapis dasar dan dua lapis helai di atasnya (tools/rambut.py), tepinya habis per helai,
// kilapnya memanjang mengikuti arah helai (dua kilap: putih di kulit helai, sewarna rambut di dalamnya).
// Gambar rambut: r terang helai, gb arah helai di peta UV (sudut dobel), a tinggi helai. Warna titik: r terbuka ke langit,
// g tebal rambut, b jauh dari garis rambut. Bulu mata tidak punya warna titik dan memakai jalan sederhana (helaian = false).
render_mode cull_disabled, alpha_to_coverage;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D helai : source_color, filter_linear_mipmap;      // bulu mata
uniform sampler2D peta : filter_linear_mipmap_anisotropic;         // rambut kepala
uniform vec3 warna : source_color = vec3(0.05, 0.04, 0.035);
uniform bool helaian = false;
uniform float lapis = 0.0;          // 0 dasar, 1 dan 2 helai yang mencuat di atasnya
uniform vec4 ayun = vec4(0.0);      // ujung rambut tertinggal dari kepala (ruang kepala)

varying vec3 serat;      // arah helai di titik ini
varying vec3 dari_ubun;  // arah menjauhi ubun-ubun, untuk menentukan ujung mana dari helai yang ujungnya
varying vec2 sinar;      // kekuatan kilap putih dan kilap sewarna

void vertex() {
	dari_ubun = MODELVIEW_NORMAL_MATRIX * (VERTEX - vec3(0.0, 1.76, 0.0));
	VERTEX += NORMAL * lapis * 0.0022 * COLOR.g;
	float ujung = smoothstep(0.05, 0.22, length(VERTEX - vec3(0.0, 1.68, 0.02)));
	VERTEX += ayun.xyz * ujung + NORMAL * ayun.w * ujung * 0.006 * sin(TIME * 17.0 + VERTEX.x * 60.0 + VERTEX.y * 40.0);
}

void fragment() {
	vec3 w = lurus(warna);
	vec4 g;
	if (helaian) {
		g = texture(peta, UV);
		vec2 dua = g.gb * 2.0 - 1.0;
		float th = 0.5 * atan(dua.y, dua.x);
		vec3 n = NORMAL;
		serat = normalize(TANGENT * cos(th) - BINORMAL * sin(th));
		serat *= dot(serat, dari_ubun) < 0.0 ? -1.0 : 1.0;      // arah di gambar tidak punya pangkal dan ujung
		serat = normalize(serat - n * dot(serat, n) + n * (g.r - 0.5) * 0.35);      // helai tidak persis rebah: kilapnya pecah per helai
		float dalam = mix(0.35, 1.0, g.r) * mix(0.55, 1.0, COLOR.r) * (0.80 + 0.20 * lapis);
		vec3 dasar = w * 1.2 + vec3(0.006, 0.0052, 0.005);
		ALBEDO = dasar * dalam * 1.35;
		sinar = vec2(0.040 * smoothstep(0.3, 1.0, g.r), 0.35 * g.r);
		// langit terpantul di helai yang membelakangi tanah
		vec3 atas = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		float sl = sqrt(max(1.0 - pow(dot(serat, normalize(atas + VIEW)), 2.0), 0.0));
		float buka = clamp(dot(n, atas) * 0.6 + 0.4, 0.0, 1.0) * COLOR.r;
		EMISSION = (vec3(0.014, 0.015, 0.018) + dasar * 0.5) * buka * pow(sl, 10.0) * (0.25 + 1.1 * g.r);
		ALPHA_SCISSOR_THRESHOLD = lapis < 0.5 ? 0.30 : (lapis < 1.5 ? 0.62 : 0.80);
		ROUGHNESS = 0.6;
		ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(peta, 0));
	} else {
		g = texture(helai, UV);
		ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(helai, 0));
		ALBEDO = w * 1.25 * (0.45 + 2.0 * lurus(g.rgb).r);
		serat = vec3(0.0);
		sinar = vec2(0.0);
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		ROUGHNESS = 0.6;
	}
	ALPHA = g.a;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	SPECULAR = 0.2;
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
	if (helaian) {
		vec3 h = normalize(LIGHT + VIEW);
		float muka = clamp(nl * 1.4 + 0.25, 0.0, 1.0) * ATTENUATION;
		vec3 t1 = normalize(serat + NORMAL * 0.10);
		vec3 t2 = normalize(serat - NORMAL * 0.14);
		SPECULAR_LIGHT += (vec3(sinar.x) * kilap(t1, h, 90.0) + ALBEDO * sinar.y * kilap(t2, h, 22.0)) * muka * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
