shader_type spatial;
// Papan iklan LED di tepi lapangan: gambarnya bergeser tiap beberapa detik.
render_mode unshaded;
#include "res://shaders/warna.gdshaderinc"
uniform sampler2D gambar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float terang = 0.92;
void fragment() {
	float t = TIME / 9.0;
	float geser = floor(t) + smoothstep(0.9, 1.0, fract(t));
	ALBEDO = lurus4(texture(gambar, vec2(UV.x + geser / 6.0, UV.y))).rgb * terang;
	ALBEDO = balik(ALBEDO);
}
