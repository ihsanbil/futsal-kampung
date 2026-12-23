shader_type spatial;
// Warga menonton: satu tubuh kecil digandakan lewat MultiMesh (tools/bikin_warga.py).
// COLOR = warna baju, INSTANCE_CUSTOM.r = gelap kulit, .a = fase. UV.x = bobot lengan, UV.y = bagian badan.
render_mode diffuse_lambert_wrap, specular_disabled;

uniform float riuh = 0.0;     // 0 tenang, 1 lompat dan angkat tangan
varying vec3 warna;

void vertex() {
	float acak = INSTANCE_CUSTOM.a;
	float fase = acak * 6.283;
	float s = clamp(riuh * (0.5 + 1.0 * fract(acak * 7.3)), 0.0, 1.0);
	float irama = sin(TIME * (6.5 + 2.5 * fract(acak * 3.1)) + fase);
	vec3 diam = VERTEX;
	if (UV.x > 0.01) {
		// tiap orang punya sikap tenang sendiri: bersedekap, tangan di depan, atau tergantung
		float sikap = fract(acak * 5.7);
		float a = -(s * (2.5 + 0.35 * irama) + (1.0 - s) * (sikap > 0.55 ? 0.75 * sikap : 0.05) + 0.05 * sin(TIME * 1.3 + fase)) * UV.x;
		vec2 o = VERTEX.yz - vec2(1.46, 0.0);
		VERTEX.y = 1.46 + o.x * cos(a) - o.y * sin(a);
		VERTEX.z = o.x * sin(a) + o.y * cos(a);
		NORMAL = normalize(vec3(NORMAL.x, NORMAL.y * cos(a) - NORMAL.z * sin(a), NORMAL.y * sin(a) + NORMAL.z * cos(a)));
	}
	// badan mengikuti irama: lutut menekuk, bahu bergoyang, kepala menoleh
	VERTEX.y += max(0.0, irama) * 0.24 * s;
	float atas = smoothstep(0.7, 1.7, diam.y);
	VERTEX.x += (sin(TIME * 1.1 + fase) * 0.05 + (fract(acak * 11.0) - 0.5) * 0.14) * atas;
	VERTEX.z += (fract(acak * 17.0) - 0.4) * 0.12 * atas;
	float rona = 0.8 + 0.4 * fract(acak * 23.0);
	if (UV.y < 0.2) {
		warna = COLOR.rgb;
	} else if (UV.y < 0.4) {
		warna = mix(vec3(0.46, 0.235, 0.13), vec3(0.2, 0.09, 0.045), INSTANCE_CUSTOM.r);
	} else if (UV.y < 0.6) {
		warna = mix(vec3(0.014, 0.018, 0.035), vec3(0.09, 0.07, 0.05), INSTANCE_CUSTOM.g * INSTANCE_CUSTOM.g);
	} else if (UV.y < 0.8) {
		warna = vec3(0.011, 0.008, 0.007);
	} else {
		// kerudung: hitam, krem, biru tua, marun, dusty pink, hijau lumut
		int k = int(fract(acak * 31.0) * 6.0);
		const vec3 kerudung[6] = vec3[](vec3(0.012, 0.012, 0.015), vec3(0.48, 0.40, 0.29), vec3(0.025, 0.04, 0.11), vec3(0.14, 0.018, 0.03), vec3(0.42, 0.21, 0.20), vec3(0.09, 0.11, 0.05));
		warna = kerudung[k] * rona;
	}
	// bayangan antar badan: makin ke kaki makin gelap
	warna *= mix(0.4, 1.0, smoothstep(0.55, 1.45, diam.y));
}

void fragment() {
	ALBEDO = warna;
	ROUGHNESS = 0.75;
}
