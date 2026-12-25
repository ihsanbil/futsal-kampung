shader_type spatial;
// Bayangan kapsul di turnamen malam (lihat bayang.gd): satu bahan untuk tiap tiang sorot, jadi kaki pemain punya empat bayangan bersilang.
// Gelapnya mengikuti bagian cahaya yang benar-benar datang dari tiang itu: dekat tiang pekat, di seberang tipis.
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled;
uniform int ke = 0;             // tiang ke berapa
uniform vec3 lampu[4];
uniform vec3 bidik[4];
uniform float ambien = 0.22;    // cahaya lain yang tetap mengisi bayangan
varying vec2 di;
varying flat vec3 ukur;         // panjang : tebal, tebal (meter), gelap
varying flat float kabur;

// Rumus SpotLight3D dengan setelan di field.gd _tiang_sorot
float terang(int i, vec3 w) {
	vec3 d = w - lampu[i];
	float j = length(d);
	d /= j;
	float a = pow(j / 34.0, 4.0);
	a = pow(max(1.0 - a, 0.0), 2.0) * pow(j, -0.75);
	float tepi = (1.0 - max(dot(d, normalize(bidik[i] - lampu[i])), 0.5299)) / (1.0 - 0.5299);
	return (i < 2 ? 1.0 : 0.56) * a * -d.y * (1.0 - pow(max(tepi, 0.0001), 0.7));
}

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	float r = MODEL_MATRIX[2].x;
	vec3 d = normalize((a + b) * 0.5 - lampu[ke]);
	d.y = min(d.y, -0.24);
	float ta = max(a.y, 0.0);
	float tb = max(b.y, 0.0);
	vec2 qa = a.xz - d.xz / d.y * ta;
	vec2 qb = b.xz - d.xz / d.y * tb;
	if (distance(a, b) < 0.001) {
		vec2 v = d.xz * (r / -d.y) * 0.8;
		qa -= v;
		qb += v;
	}
	kabur = 0.03 + 0.035 * min(ta, tb);
	r += kabur * 0.5;
	vec2 u = qb - qa;
	float p = length(u);
	u = p > 0.001 ? u / p : vec2(1.0, 0.0);
	float s = p * 0.5 + r;
	vec2 tengah = (qa + qb) * 0.5;
	vec2 g = tengah + u * VERTEX.x * s + vec2(-u.y, u.x) * VERTEX.z * r;
	di = vec2(VERTEX.x * s / r, VERTEX.z);
	vec3 t = vec3(tengah.x, 0.0, tengah.y);
	float semua = ambien * 0.06;
	for (int i = 0; i < 4; i++) {
		semua += terang(i, t);
	}
	ukur = vec3(s / r, r, min(MODEL_MATRIX[2].z * terang(ke, t) / semua * 1.35, 0.78));
	// bentuk tanah sama dengan medan.gd
	float h = sin(0.83 * g.x + 1.3) * cos(0.97 * g.y - 0.4) * 0.6 + sin(1.9 * g.x - 0.7 * g.y) * 0.25 + sin(0.45 * g.x + 1.6 * g.y + 2.0) * 0.15;
	h *= 0.022 * smoothstep(22.5, 20.0, abs(g.x)) * smoothstep(12.5, 10.5, abs(g.y));
	vec3 w = vec3(g.x, h, g.y);
	// di layar tepat di tanah yang bergelombang, tetapi kedalamannya satu bidang datar di atas gelombang tertinggi:
	// kalau tidak, ruas yang bertumpuk saling mendahului dan sendinya bertitik gelap
	vec3 mata = CAMERA_POSITION_WORLD;
	w = mata + (w - mata) * (mata.y - 0.024) / max(mata.y - w.y, 0.05);
	// tiap tiang satu lapis, dan di dalamnya ruas berikutnya sedikit lebih jauh (enam ruas pertama gawang): ruas yang bertumpuk tidak dobel gelap
	float lapis = 0.0004 + 0.0005 * float(ke) + 0.00005 * float(9 - (INSTANCE_ID + 4) % 10);
	w = mix(w, mata, lapis);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	float d = length(vec2(max(abs(di.x) - (ukur.x - 1.0), 0.0), di.y));
	float px = max(fwidth(d), 0.001);
	// ujung ruas bertepi tegas: kalau ikut kabur, sambungan lutut dan siku tampak terputus
	float lembut = kabur / ukur.y * (1.0 - smoothstep(-0.6, 0.0, abs(di.x) - (ukur.x - 1.0)));
	float a = 1.0 - smoothstep(1.0 - lembut - px, 1.0, d);
	if (a * ukur.z < 0.02 || a < 0.3) {
		discard;
	}
	ALBEDO = vec3(0.01, 0.011, 0.018);
	ALPHA = a * (OUTPUT_IS_SRGB ? 1.0 - pow(1.0 - ukur.z, 0.4545) : ukur.z);      // OpenGL mencampur di ruang sRGB
}
