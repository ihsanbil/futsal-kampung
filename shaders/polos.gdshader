shader_type spatial;
// Mata, gigi, dan sepatu bertekstur. Bagian putih sepatu diwarnai; bagian gelap (sol, jaring) tetap gelap.
render_mode specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"
#include "res://shaders/kain.gdshaderinc"

uniform sampler2D gambar : source_color, filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(1.0);
uniform vec3 aksen : source_color = vec3(1.0);
uniform int pola = 0;           // sepatu: 0 polos, 1 dua warna, 2 gradasi, 3 belang
uniform int jenis = 0;          // 0 mata, 1 gigi, 2 sepatu, 3 gigi, gusi, dan lidah kepala baru, 4 mata berdampingan (kiri di separuh kiri gambar)

void fragment() {
	vec3 c = lurus4(texture(gambar, UV)).rgb;
	if (jenis == 4) {
		vec2 dari = (UV - vec2(UV.x < 0.5 ? 0.2424 : 0.7566, 0.454)) * vec2(2.0, 1.0);
		float d = length(dari);
		float iris = 1.0 - smoothstep(0.21, 0.25, d);
		// kelopak atas dan bulu mata membayangi bagian atas mata, sudut-sudutnya lebih gelap
		ALBEDO = c * 0.66 * mix(1.0, 0.42, smoothstep(0.02, 0.26, -dari.y)) * mix(1.0, 0.55, smoothstep(0.24, 0.46, abs(dari.x)));
		ROUGHNESS = 0.08;
		SPECULAR = 0.6;
		NORMAL = normalize(NORMAL + (TANGENT * dari.x - BINORMAL * dari.y) * 1.0 * iris);
		vec3 r = reflect(-VIEW, NORMAL);
		EMISSION = vec3(0.85, 0.90, 1.0) * (0.75 * smoothstep(0.955, 0.985, dot(r, normalize(vec3(0.34, 0.34, 0.87)))) + 0.02 * smoothstep(0.0, 0.8, r.y));
	} else if (jenis == 3) {
		// UV.x gelapnya: jauh di dalam mulut cahaya dan pantulan langit tidak sampai
		ALBEDO = lurus(COLOR.rgb) * 0.95 * UV.x;
		ROUGHNESS = 0.30;
		SPECULAR = 0.45 * UV.x;
		AO = UV.x;
		AO_LIGHT_AFFECT = 0.7;
	} else if (jenis == 0) {
		ALBEDO = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.85) * 0.62;
		ROUGHNESS = 0.06;
		SPECULAR = 0.7;
		// kornea menonjol di depan iris; pantulan langit selalu ada di sana, supaya mata terlihat hidup juga di tempat teduh
		vec2 dari = UV - (UV.x + (1.0 - UV.y) > 1.0 ? vec2(0.7083, 0.298) : vec2(0.2917, 0.709));
		float iris = 1.0 - smoothstep(0.10, 0.13, length(dari));
		NORMAL = normalize(NORMAL + (TANGENT * dari.x - BINORMAL * dari.y) * 2.2 * iris);
		vec3 r = reflect(-VIEW, NORMAL);
		EMISSION = vec3(0.85, 0.90, 1.0) * (0.8 * smoothstep(0.955, 0.985, dot(r, normalize(vec3(0.34, 0.34, 0.87)))) + 0.025 * smoothstep(0.0, 0.8, r.y));
	} else if (jenis == 1) {
		ALBEDO = c * 0.8;
		ROUGHNESS = 0.25;
	} else {
		float t = dot(c, vec3(0.3, 0.6, 0.1));
		ALBEDO = mix(vec3(t) * 1.1, pola_sepatu(lurus(warna), lurus(aksen), pola, UV) * clamp(t * 1.75, 0.0, 1.15), smoothstep(0.12, 0.3, t));
		ROUGHNESS = 0.42;
		SPECULAR = 0.45;
		AO = COLOR.r;
		AO_LIGHT_AFFECT = 0.4;
	}
	ALBEDO = balik(ALBEDO);
	EMISSION = balik(EMISSION);
}
