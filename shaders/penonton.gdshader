shader_type spatial;
// Warga menonton: satu mesh kecil digandakan lewat MultiMesh.
// COLOR = warna baju, INSTANCE_CUSTOM.r = gelap kulit, .a = fase. UV.x = 1 untuk lengan, UV.y = bagian badan.
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float riuh = 0.0;     // 0 tenang, 1 lompat dan angkat tangan
varying vec3 warna;

void vertex() {
	float acak = INSTANCE_CUSTOM.a;
	float fase = acak * 6.283;
	float s = clamp(riuh * (0.5 + 1.0 * fract(acak * 7.3)), 0.0, 1.0);
	float irama = sin(TIME * (6.5 + 2.5 * fract(acak * 3.1)) + fase);
	if (UV.x > 0.5) {
		float a = -(s * (2.5 + 0.35 * irama) + 0.1 * sin(TIME * 1.3 + fase));
		vec2 o = VERTEX.yz - vec2(1.28, 0.0);
		VERTEX.y = 1.28 + o.x * cos(a) - o.y * sin(a);
		VERTEX.z = o.x * sin(a) + o.y * cos(a);
		NORMAL = normalize(vec3(NORMAL.x, NORMAL.y * cos(a) - NORMAL.z * sin(a), NORMAL.y * sin(a) + NORMAL.z * cos(a)));
	}
	VERTEX.y += max(0.0, irama) * 0.24 * s;
	VERTEX.x += sin(TIME * 1.1 + fase) * 0.03 * VERTEX.y;
	if (UV.y < 0.5) {
		warna = COLOR.rgb;
	} else if (UV.y < 1.5) {
		warna = mix(vec3(0.7, 0.41, 0.24), vec3(0.42, 0.215, 0.115), INSTANCE_CUSTOM.r);
	} else if (UV.y < 2.5) {
		warna = mix(vec3(0.012, 0.016, 0.04), vec3(0.06, 0.045, 0.035), INSTANCE_CUSTOM.g);
	} else {
		warna = INSTANCE_CUSTOM.b > 0.72 ? COLOR.brg * 0.8 : vec3(0.02, 0.014, 0.012);
	}
}

void fragment() {
	ALBEDO = warna;
	EMISSION = warna * 0.05;   // muka tidak hilang saat membelakangi matahari
	ROUGHNESS = 0.65;
}
