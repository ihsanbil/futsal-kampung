shader_type spatial;
// Warung, gerobak, dan barang kampung dari assets/kampung (tools/aset_kampung.py). Satu bahan untuk semuanya:
// UV2.x = nomor petak tekstur (0 polos), pecahan setengah = logam. COLOR = akar dari separuh (cat x bayangan sudut), alpha = kekasaran.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2DArray susun : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float goyang = 0.0;      // pohon: puncaknya bergeser sekian meter kena angin
varying flat float petak;

void vertex() {
	petak = UV2.x;
	if (goyang > 0.0) {
		vec3 w = MODEL_MATRIX[3].xyz;
		float t = max(VERTEX.y - 0.6, 0.0) * 0.16;
		float f = sin(TIME * 1.1 + w.x * 0.7 + w.z * 0.5) + 0.35 * sin(TIME * 3.1 + VERTEX.x * 1.7 + VERTEX.z * 1.3);
		VERTEX.x += f * goyang * t * t;
		VERTEX.z += f * goyang * 0.5 * t * t;
	}
}

void fragment() {
	float p = floor(petak + 0.25);
	vec3 c = COLOR.rgb * COLOR.rgb * 2.0;
	if (p > 0.5) {
		c *= lurus4(texture(susun, vec3(UV, p))).rgb;
	}
	ALBEDO = balik(min(c, vec3(0.92)));
	METALLIC = petak - p > 0.2 ? 0.65 : 0.0;
	ROUGHNESS = clamp(COLOR.a, 0.12, 1.0);
	SPECULAR = 0.4;
	if (goyang > 0.0) {
		BACKLIGHT = c * 0.35;
	}
}
