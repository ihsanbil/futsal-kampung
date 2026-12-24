shader_type spatial;
// Rambut dan bulu mata: helai bertembus, kilap memanjang mengikuti arah helai.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx, alpha_to_coverage;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D helai : source_color, filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(0.05, 0.04, 0.035);
uniform vec4 ayun = vec4(0.0);      // ujung rambut tertinggal dari kepala (ruang kepala)

void vertex() {
	float ujung = smoothstep(0.05, 0.22, length(VERTEX - vec3(0.0, 1.68, 0.02)));
	VERTEX += ayun.xyz * ujung + NORMAL * ayun.w * ujung * 0.006 * sin(TIME * 17.0 + VERTEX.x * 60.0 + VERTEX.y * 40.0);
}

void fragment() {
	vec4 t = lurus4(texture(helai, UV));
	// rambut paling hitam pun memantulkan langit-langit: pangkal gelap, ujung helai dan puncak kepala lebih terang
	vec3 dasar = lurus(warna) * 1.25 + vec3(0.0105, 0.0095, 0.0095);
	ALBEDO = dasar * (0.45 + 2.0 * t.r);
	float pinggir = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float puncak = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	EMISSION = (dasar * 1.2 + 0.012) * (0.25 + 1.2 * t.r) * (1.2 * pinggir + 1.1 * puncak * puncak);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(helai, 0));
	ROUGHNESS = 0.42 + 0.2 * (1.0 - t.r);
	SPECULAR = 0.35 * t.r + 0.1;
	RIM = 0.25;
	RIM_TINT = 0.6;
	ALBEDO = balik(ALBEDO);
	EMISSION = balik(EMISSION);
}
