shader_type spatial;
// Daun bertekstur lubang dari assets/kampung/daun.png. UV2.x = nomor lembarnya.
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2DArray susun : source_color, filter_linear_mipmap;
uniform float goyang = 0.10;
varying flat float petak;

void vertex() {
	petak = UV2.x;
	vec3 w = MODEL_MATRIX[3].xyz;
	float t = max(VERTEX.y - 0.6, 0.0) * 0.16;
	float f = sin(TIME * 1.1 + w.x * 0.7 + w.z * 0.5) + 0.35 * sin(TIME * 3.1 + VERTEX.x * 1.7 + VERTEX.z * 1.3);
	VERTEX.x += f * goyang * t * t;
	VERTEX.z += f * goyang * 0.5 * t * t;
}

void fragment() {
	vec4 g = lurus4(texture(susun, vec3(UV, floor(petak + 0.25))));
	vec3 c = COLOR.rgb * COLOR.rgb * 2.0 * g.rgb;
	// dari jauh lembar kecilnya rata-rata, lubangnya makin pekat: ambangnya ikut turun supaya pohonnya tidak gundul
	vec2 px = fwidth(UV) * 512.0;
	if (g.a < mix(0.42, 0.16, clamp(max(px.x, px.y) * 0.12, 0.0, 1.0))) {
		discard;
	}
	ALBEDO = balik(c);
	BACKLIGHT = c * 0.45;
	ROUGHNESS = 0.7;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
