shader_type spatial;
// Kain jersey, celana, kaos kaki: motif digambar dari posisi istirahat titik (UV2 = x,y ; UV.x = z),
// kain dilonggarkan supaya tidak menempel di badan; lipatan dan anyaman dari tekstur, bukan geometri.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D kain : filter_linear_mipmap, repeat_enable;   // r lipatan, g anyaman, b lipatan lembut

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
	vec3 c = mix(vec3(dot(warna, vec3(0.3, 0.6, 0.1))), warna, 0.9) * 0.88 + 0.012;     // kain tidak pernah semurni cat layar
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
	} else if (bagian == 1) {
		float sisi = step(0.135, ax) * step(abs(diam.z + 0.005), 0.026);
		c = mix(c, aksen, sisi);
	} else {
		c = mix(c, aksen, step(0.405, diam.y));
	}
	// lipatan: tinggi permukaan dari tekstur, dibelokkan ke arah cahaya lewat turunan layar
	vec2 uv = vec2(diam.x + diam.z * 0.8 * sign(diam.x), diam.y) * (bagian == 2 ? 3.0 : 1.55) + (diam.z > 0.0 ? 0.0 : 0.43);
	vec4 k = texture(kain, uv);
	float dalamnya = bagian == 2 ? 0.004 : (bagian == 0 ? mix(0.019, 0.008, smoothstep(1.1, 1.45, diam.y) * (1.0 - smoothstep(0.16, 0.24, ax))) : 0.017);
	float h = k.r * dalamnya;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	n = normalize(abs(det) * n - g + n * 1e-9);
	c *= 0.72 + 0.42 * k.b + 0.10 * (k.r - 0.5);
	c *= 0.94 + 0.12 * texture(kain, uv * 9.0).g;
	if (bagian == 2) {
		c *= 0.9 + 0.1 * smoothstep(-0.6, 0.6, sin(atan(diam.x - sign(diam.x) * 0.13, diam.z + 0.03) * 40.0));      // rajutan
	}
	if (!FRONT_FACING) {
		n = -n;
		c *= bagian == 2 ? 0.95 : 0.35;
	}
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = 0.78;
	SPECULAR = 0.3;
	RIM = 0.12;
	RIM_TINT = 0.8;
}
