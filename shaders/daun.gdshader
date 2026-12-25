shader_type spatial;
// Daun pohon dan pelepah: lembar bergambar yang dilubangi, bergoyang kena angin, tembus cahaya dari belakang.
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D gambar : source_color, filter_linear_mipmap;
uniform float goyang = 0.05;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = sin(TIME * 1.3 + w.x * 0.6 + w.z * 0.4) + 0.5 * sin(TIME * 2.9 + w.x * 2.1);
	VERTEX.x += f * goyang * COLOR.a;
	VERTEX.y += f * goyang * 0.4 * COLOR.a;
}

void fragment() {
	vec4 g = lurus4(texture(gambar, UV));
	ALPHA = g.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(gambar, 0));
	ALBEDO = g.rgb * COLOR.rgb;
	ROUGHNESS = 0.7;
	BACKLIGHT = g.rgb * COLOR.rgb * 0.45;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = balik(ALBEDO);
}
