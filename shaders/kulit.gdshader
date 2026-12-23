shader_type spatial;
// Kulit, rambut, sepatu. Kulit: cahaya merembes sedikit melewati batas bayangan dan memerah di sana, mengilap tipis karena keringat.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D gambar : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 warna : source_color = vec3(1.0);
uniform float jenis = 0.0;      // 0 kulit, 1 rambut, 2 sepatu

void fragment() {
	vec3 c = texture(gambar, UV).rgb * warna;
	float hadap = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	if (jenis < 0.5) {
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.8);
		c = mix(c * vec3(1.0, 0.78, 0.68), c, smoothstep(0.0, 0.55, hadap)) * 0.97;
		ROUGHNESS = 0.52;
		SPECULAR = 0.42;
	} else if (jenis < 1.5) {
		ROUGHNESS = 0.55;
		SPECULAR = 0.35;
	} else {
		ROUGHNESS = 0.38;
		SPECULAR = 0.5;
	}
	ALBEDO = c;
}
