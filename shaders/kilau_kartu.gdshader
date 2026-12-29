shader_type canvas_item;
render_mode blend_add;
// Kilau foil: satu pita cahaya menyapu miring, lalu diam sebentar.
uniform vec4 warna : source_color = vec4(1.0);
void fragment() {
	vec2 p = UV * vec2(300.0, 420.0);
	float w = fract(TIME * 0.24) * 2.4 - 0.5;
	float d = (p.x + p.y * 0.42) / 476.0 - w;
	float pita = smoothstep(0.13, 0.0, abs(d)) * 0.34 + smoothstep(0.035, 0.0, abs(d + 0.15)) * 0.22;
	vec2 q = abs(p - vec2(150.0, 210.0)) - vec2(133.0, 193.0);
	float tepi = 1.0 - smoothstep(-1.5, 0.0, length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 17.0);
	COLOR = vec4(mix(vec3(1.0), warna.rgb, 0.5) * pita * tepi, 1.0);
}
