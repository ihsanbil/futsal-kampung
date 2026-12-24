shader_type spatial;
// Mata, gigi, dan sepatu bertekstur. Bagian putih sepatu diwarnai; bagian gelap (sol, jaring) tetap gelap.
render_mode specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"
#include "res://shaders/kain.gdshaderinc"

uniform sampler2D gambar : source_color, filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(1.0);
uniform vec3 aksen : source_color = vec3(1.0);
uniform int pola = 0;           // sepatu: 0 polos, 1 dua warna, 2 gradasi, 3 belang
uniform int jenis = 0;          // 0 mata, 1 gigi, 2 sepatu

void fragment() {
	vec3 c = lurus4(texture(gambar, UV)).rgb;
	if (jenis == 0) {
		ALBEDO = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.6) * 0.72;
		ROUGHNESS = 0.06;
		SPECULAR = 0.7;
		// setitik pantulan langit supaya mata terlihat hidup walau di tempat teduh
		vec3 r = reflect(-VIEW, NORMAL);
		vec3 atas = normalize((VIEW_MATRIX * vec4(0.35, 0.75, 0.55, 0.0)).xyz);
		EMISSION = vec3(0.9) * smoothstep(0.965, 0.985, dot(r, atas));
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
