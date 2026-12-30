shader_type spatial;
// Kali kampung: keruh kehijauan, beriak pelan ke timur, memantulkan langit sore dan bayangan pohon di tepinya.
render_mode specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"

uniform vec3 warna_dalam : source_color = vec3(0.20, 0.24, 0.15);
uniform vec3 siluet : source_color = vec3(0.13, 0.15, 0.08);
uniform float arus = 1.0;      // sawah nyaris diam
uniform sampler2D riak : filter_linear_mipmap, repeat_enable;
uniform sampler2D langit : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 a = texture(riak, p / vec2(5.2, 3.1) - vec2(TIME * 0.055, TIME * 0.012) * arus).rg - 0.5;
	vec2 b = texture(riak, p.yx / vec2(2.3, 4.4) + vec2(TIME * 0.021, -TIME * 0.07) * arus).rg - 0.5;
	vec3 posisi = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 v = normalize(posisi - CAMERA_POSITION_WORLD);
	float jauh = length(posisi - CAMERA_POSITION_WORLD);
	vec2 m = (a + b) * mix(0.12, 0.55, arus) / (1.0 + jauh * 0.03);
	vec3 n = normalize(vec3(m.x, 1.0, m.y));
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	vec2 uv = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
	vec3 lg = lurus4(textureLod(langit, uv, 2.0)).rgb;
	float atap = 0.13 + 0.05 * sin(uv.x * 53.0) + 0.03 * sin(uv.x * 121.0 + 1.0);
	lg = mix(lurus(siluet), lg, smoothstep(atap - 0.04, atap + 0.04, r.y));
	float fres = 0.05 + 0.95 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 4.0);
	ALBEDO = balik(lurus(warna_dalam) * (0.75 + 0.9 * (a.x + b.y + 0.3)));
	EMISSION = balik(lg * fres * 0.85);
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
