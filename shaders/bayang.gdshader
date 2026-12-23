shader_type spatial;
// Bayangan kapsul (lihat bayang.gd). Cahaya matahari: tepi tegas, tumpukan antar-ruas ditahan kedalaman.
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled;
uniform float medan = 0.0;      // 1 = semen gang yang bergelombang, rumus sama dengan medan.gd
uniform float pekat = 0.6;
varying flat vec4 ruas;         // panjang : tebal, tebal (meter), kuat

void vertex() {
	ruas = INSTANCE_CUSTOM;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(0.83 * w.x + 1.3) * cos(0.97 * w.z - 0.4) * 0.6 + sin(1.9 * w.x - 0.7 * w.z) * 0.25 + sin(0.45 * w.x + 1.6 * w.z + 2.0) * 0.15;
	w.y += medan * h * 0.022 * smoothstep(22.5, 20.0, abs(w.x)) * smoothstep(12.5, 10.5, abs(w.z));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(ruas.x, 1.0);
	float d = length(vec2(max(abs(p.x) - (ruas.x - 1.0), 0.0), p.y));      // 0 di sumbu, 1 di tepi
	float tepi = 1.0 - 0.03 / ruas.y;
	float px = max(fwidth(d), 0.001);
	float a = 1.0 - smoothstep(tepi - px, tepi + px, d);
	if (a * ruas.z < 0.35) {
		discard;
	}
	ALBEDO = vec3(0.02, 0.025, 0.05);
	ALPHA = a * pekat * ruas.z;
}
