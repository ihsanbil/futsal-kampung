shader_type spatial;
// Bulu mata kepala baru: helai tipis yang tembus pandang, bukan digunting, supaya tidak tampak seperti maskara tebal.
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled, specular_disabled;

uniform sampler2D helai : filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(0.05, 0.04, 0.035);

void fragment() {
	ALBEDO = warna;
	ALPHA = texture(helai, UV).a * mix(0.85, 0.45, COLOR.r);      // COLOR.r 1: bulu mata bawah
	ROUGHNESS = 0.9;
}
