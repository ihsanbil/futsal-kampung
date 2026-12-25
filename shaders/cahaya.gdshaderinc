// Cahaya untuk pemain, dipakai bersama kain, kulit, dan jauh supaya tampak sama dari dekat dan dari kamera laga.
// Sebelum #include: KULIT = benar kalau titik ini kulit, TIPIS = seberapa tipis dagingnya.
void light() {
	float nl = dot(NORMAL, LIGHT);
	if (KULIT) {
		// merah merembes paling jauh melewati batas terang, biru paling sedikit; tembus dari belakang di bagian tipis
		vec3 w = vec3(0.24, 0.13, 0.09);
		DIFFUSE_LIGHT += clamp((vec3(nl) + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
		float tembus = 0.8 * pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.35)), 0.0, 1.0), 2.5) + 0.35 * clamp(-nl, 0.0, 1.0);
		DIFFUSE_LIGHT += vec3(1.0, 0.24, 0.10) * tembus * TIPIS * 0.75 * (LIGHT_IS_DIRECTIONAL ? mix(ATTENUATION, 1.0, 0.35) : ATTENUATION * 0.6) * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += clamp(nl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
	vec3 h = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS;
	float a2 = a * a;
	float k = nh * nh * (a2 - 1.0) + 1.0;
	float vis = 0.25 / mix(max(clamp(nl, 0.0, 1.0) * clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.02), 1.0, a);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(LIGHT, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += a2 / (PI * k * k) * vis * f * clamp(nl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
