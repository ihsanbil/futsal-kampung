shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Bungkus foil: badannya menggembung, dan strip atasnya menggulung mengikuti jari yang merobeknya.
uniform sampler2D gambar : source_color, filter_linear_mipmap, repeat_disable;
uniform int bagian = 0;          // 0 muka, 1 belakang, 2 strip yang dirobek
uniform vec2 ukuran = vec2(3.4, 4.75);
uniform float sobek = 0.082;
uniform float robek = 0.0;       // sejauh mana robeknya, 0 sampai 1
uniform float arah = 1.0;        // 1 dari kiri, -1 dari kanan
uniform float mulut = 0.0;
uniform float isyarat = 0.0;     // cahaya kecil yang menunjukkan tempat merobek
uniform vec3 warna : source_color = vec3(1.0);
uniform float bocor = 0.0;       // cahaya dari dalam
varying vec2 uvb;
varying vec3 normal_lengkung;

float gembung(vec2 u) {
	float x = 1.0 - pow(abs(2.0 * u.x - 1.0), 3.0);
	return 0.30 * pow(max(x, 0.0), 0.7) * smoothstep(0.03, 0.30, u.y) * smoothstep(0.03, 0.26, 1.0 - u.y);
}
float gerigi(float x) {
	return sobek + 0.0035 * sin(x * 173.0) + 0.0030 * sin(x * 71.0 + 1.3);
}
void vertex() {
	float v = bagian == 2 ? UV.y * (sobek + 0.008) : mix(sobek - 0.008, 1.0, UV.y);
	uvb = vec2(UV.x, v);
	vec3 p = vec3((UV.x - 0.5) * ukuran.x, (0.5 - v) * ukuran.y, 0.0);
	normal_lengkung = vec3(0.0, 0.0, 1.0);
	if (bagian == 2) {
		float u = arah > 0.0 ? UV.x : 1.0 - UV.x;
		float s = max(robek - u, 0.0) * ukuran.x;
		if (s > 0.0) {
			float r = 0.34 + 0.05 * s;
			float t = s / r;
			p.x = arah * ((robek - 0.5) * ukuran.x - r * sin(t));
			p.z = r * (1.0 - cos(t)) + 0.02;
			p.y += 0.11 * t + 0.02 * t * t;
			normal_lengkung = normalize(vec3(arah * sin(t), 0.25, cos(t)));
		}
	} else {
		float g = gembung(uvb);
		float buka = mulut * smoothstep(0.42, 0.0, v - sobek) * (1.0 - pow(abs(2.0 * UV.x - 1.0), 2.0));
		p.z = (g + 0.34 * buka + 0.012) * (bagian == 0 ? 1.0 : -1.0);
		vec2 e = vec2(0.012, 0.0);
		normal_lengkung = normalize(vec3((gembung(uvb - e.xy) - gembung(uvb + e.xy)) / (2.0 * e.x * ukuran.x),
			(gembung(uvb + e.yx) - gembung(uvb - e.yx)) / (2.0 * e.x * ukuran.y), 1.0));
	}
	VERTEX = p;
}
void fragment() {
	float batas = gerigi(uvb.x);
	if ((bagian == 2 && uvb.y > batas) || (bagian != 2 && uvb.y < batas)) discard;
	vec2 u = mix(vec2(0.008, 0.004), vec2(0.992, 0.996), uvb);
	vec3 c = texture(gambar, u).rgb;
	bool dalam = bagian == 1 || (bagian == 2 && !FRONT_FACING);
	if (dalam) c = vec3(0.30, 0.36, 0.42) * (0.75 + 0.25 * sin(uvb.x * 260.0) * step(uvb.y, 0.055));
	// Kerutan halus supaya kilaunya pecah seperti foil, bukan plastik rata.
	vec3 n = normal_lengkung;
	n.xy += 0.10 * vec2(sin(uvb.x * 23.0 + uvb.y * 17.0) * cos(uvb.y * 31.0), sin(uvb.y * 27.0 - uvb.x * 13.0)) * (dalam ? 0.5 : 1.0);
	n = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	if (n.z < 0.0) n = -n;
	float a = pow(max(dot(n, normalize(vec3(-0.42, 0.38, 0.82))), 0.0), 26.0);
	float b = pow(max(dot(n, normalize(vec3(0.55, 0.10, 0.83))), 0.0), 44.0);
	c = c * (0.62 + 0.46 * max(dot(n, normalize(vec3(-0.25, 0.45, 0.86))), 0.0)) + vec3(0.80, 0.92, 1.0) * a * 0.30 + vec3(1.0, 0.86, 0.66) * b * 0.26;
	float x = arah > 0.0 ? uvb.x : 1.0 - uvb.x;
	// Garis sobek menyala di ujung jari, dan cahaya kartu bocor dari dalamnya.
	float garis = exp(-abs(uvb.y - sobek) * 170.0);
	float lewat = fract(TIME * 0.55) * 1.7 - 0.35;
	c += vec3(1.0, 0.95, 0.8) * garis * isyarat * (0.25 + 1.5 * exp(-pow((x - lewat) * 7.0, 2.0)));
	c += warna * bocor * (exp(-abs(uvb.y - sobek) * 14.0) * step(x, robek) * 0.9 + garis * exp(-pow((x - robek) * 9.0, 2.0)) * 1.4);
	ALBEDO = c;
}
