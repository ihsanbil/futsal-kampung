shader_type spatial;
// Kulit, rambut, sepatu: dua nada lembut dengan cahaya tepi.
render_mode diffuse_toon, specular_disabled;

uniform sampler2D gambar : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 warna : source_color = vec3(1.0);

void fragment() {
	ALBEDO = texture(gambar, UV).rgb * warna;
	ROUGHNESS = 0.6;
	RIM = 0.3;
	RIM_TINT = 0.7;
}
