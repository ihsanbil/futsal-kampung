shader_type spatial;
// Pantulan bola di lantai gedung; caranya sama dengan pantul.gdshader.
render_mode unshaded, blend_mix, depth_draw_never, cull_front, shadows_disabled, fog_disabled;
#include "res://shaders/warna.gdshaderinc"
#include "res://shaders/cermin.gdshaderinc"
uniform sampler2D gambar : source_color, filter_linear_mipmap;
varying float tinggi;
varying vec3 nw;
varying vec3 pw;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tinggi = max(w.y, 0.0);
	nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz) * vec3(1.0, -1.0, 1.0);
	pw = balikkan(w);
	POSITION = di_lantai(pw, INV_VIEW_MATRIX[3].xyz, PROJECTION_MATRIX * VIEW_MATRIX);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - pw);
	float datar = 0.25 + 0.75 * pow(1.0 - clamp(v.y, 0.0, 1.0), 2.0);
	ALBEDO = balik(lurus4(texture(gambar, UV)).rgb * 0.6);
	ALPHA = 0.46 * datar * exp(-tinggi * 1.3) * smoothstep(0.0, clamp(tinggi * 1.2, 0.12, 1.0), abs(dot(normalize(nw), v)));
}
