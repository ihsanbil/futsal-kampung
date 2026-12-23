shader_type spatial;
// Rambut dan bulu mata: helai bertembus, kilap memanjang mengikuti arah helai.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx, alpha_to_coverage;

uniform sampler2D helai : source_color, filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(0.05, 0.04, 0.035);

void fragment() {
	vec4 t = texture(helai, UV);
	ALBEDO = warna * (0.35 + 1.5 * t.r);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(helai, 0));
	ROUGHNESS = 0.42 + 0.2 * (1.0 - t.r);
	SPECULAR = 0.35 * t.r + 0.1;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
