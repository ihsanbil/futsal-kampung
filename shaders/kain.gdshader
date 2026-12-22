shader_type spatial;
// Kain jersey, celana, kaos kaki: motif digambar dari posisi istirahat titik (UV2 = x,y ; UV.x = z),
// kain dilonggarkan supaya tidak menempel di badan, bayangan dua nada seperti komik.
render_mode cull_disabled, diffuse_toon, specular_disabled;

uniform vec3 warna : source_color = vec3(0.8, 0.1, 0.15);
uniform vec3 aksen : source_color = vec3(1.0, 0.8, 0.2);
uniform int bagian = 0;   // 0 jersey, 1 celana, 2 kaos kaki
uniform int motif = 0;    // 0 polos, 1 garis tegak, 2 selempang, 3 belah dua, 4 garis dada

varying vec3 diam;

void vertex() {
	diam = vec3(UV2.x, UV2.y, UV.x);
	float g = 0.0;
	if (bagian == 0) {
		float lengan = smoothstep(0.2, 0.36, abs(diam.x));
		g = 0.004 + 0.02 * (1.0 - smoothstep(0.98, 1.34, diam.y)) * (1.0 - lengan) + 0.017 * lengan;
	} else if (bagian == 1) {
		g = 0.006 + 0.024 * (1.0 - smoothstep(0.74, 0.96, diam.y));
	}
	VERTEX += NORMAL * g;
}

void fragment() {
	vec3 c = warna;
	float ax = abs(diam.x);
	// potong kelim lurus, bukan mengikuti tepi segitiga
	if ((bagian == 0 && (diam.y < 1.016 || ax > 0.334)) || (bagian == 1 && diam.y < 0.768)) {
		discard;
	}
	if (bagian == 0) {
		float badan = 1.0 - step(0.2, ax);
		if (motif == 1) {
			c = mix(c, aksen, step(0.5, fract(diam.x * 11.0 + 0.25)) * badan);
		} else if (motif == 2) {
			float s = diam.y - 1.24 - diam.x * 1.15 * sign(diam.z + 0.01);
			c = mix(c, aksen, step(abs(s), 0.055) * badan);
		} else if (motif == 3) {
			c = mix(c, aksen, step(0.0, diam.x));
		} else if (motif == 4) {
			c = mix(c, aksen, step(abs(diam.y - 1.27), 0.045) * badan);
		}
		// kerah dan ujung lengan
		float kerah = step(1.518, diam.y) * step(ax, 0.12);
		float ujung = step(0.316, ax);
		c = mix(c, aksen, max(kerah, ujung));
		// lipatan kain di pinggang
		float lipat = sin(diam.y * 95.0 + diam.x * 26.0) * sin(diam.x * 34.0 + diam.z * 20.0);
		c *= 1.0 - 0.09 * smoothstep(0.35, 0.95, lipat) * (1.0 - smoothstep(1.0, 1.25, diam.y));
	} else if (bagian == 1) {
		float sisi = step(0.135, ax) * step(abs(diam.z + 0.005), 0.026);
		c = mix(c, aksen, sisi);
	} else {
		c = mix(c, aksen, step(0.405, diam.y));
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.45;
	}
	ALBEDO = c;
	ROUGHNESS = 0.55;
	RIM = 0.35;
	RIM_TINT = 0.6;
}
