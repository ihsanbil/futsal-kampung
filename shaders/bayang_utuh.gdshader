shader_type spatial;
// Bayangan matahari sore, satu bentuk utuh tiap badan (lihat bayang.gd). Sepuluh ruas badan dilebur jadi satu siluet,
// tepinya makin lembut makin jauh dari kaki, dan dua badan yang bayangannya bertumpuk tidak dobel gelap.
// Titipan di MODEL_MATRIX: [0] nomor badan, tetangga 1, tetangga 2; [1] tetangga 3, kuat, jenis; [2].xz kaki; [3].y tinggi lantai.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
const int BADAN = 72;
uniform vec4 ruas[720];         // tiap badan sepuluh: ujung a dan b di tanah
uniform vec2 arah = vec2(1.0, 0.0);      // ke mana bayangan jatuh
uniform float landai = 0.51;    // tinggi benda tiap meter panjang bayangannya
uniform float medan = 1.0;      // 1 = semen gang yang bergelombang, rumus sama dengan medan.gd
uniform float pekat = 0.6;
// tebal di ujung a dan b. Baris: badan, bola, gawang
const vec2 TEBAL[30] = vec2[](
	vec2(0.15, 0.185), vec2(0.10, 0.10), vec2(0.10, 0.068), vec2(0.10, 0.068), vec2(0.065, 0.045), vec2(0.065, 0.045), vec2(0.06, 0.045), vec2(0.06, 0.045), vec2(0.043, 0.038), vec2(0.043, 0.038),
	vec2(0.10), vec2(0.10), vec2(0.10), vec2(0.10), vec2(0.10), vec2(0.10), vec2(0.10), vec2(0.10), vec2(0.10), vec2(0.10),
	vec2(0.04), vec2(0.04), vec2(0.04), vec2(0.04), vec2(0.04), vec2(0.04), vec2(0.04), vec2(0.04), vec2(0.04), vec2(0.04));
varying vec2 tanah;
varying flat ivec4 siapa;       // nomor badan ini dan tiga tetangganya (-1 kosong)
varying flat vec4 kaki;         // xz, kuat, jenis

void vertex() {
	int ini = int(MODEL_MATRIX[0].x + 0.5);
	siapa = ivec4(ini, int(floor(MODEL_MATRIX[0].y + 0.5)), int(floor(MODEL_MATRIX[0].z + 0.5)), int(floor(MODEL_MATRIX[1].x + 0.5)));
	kaki = vec4(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z, MODEL_MATRIX[1].y, MODEL_MATRIX[1].z);
	vec2 lintang = vec2(-arah.y, arah.x);
	vec2 a = vec2(1e5);
	vec2 b = vec2(-1e5);
	for (int i = 0; i < 10; i++) {
		vec4 s = ruas[ini * 10 + i];
		vec2 p = vec2(dot(s.xy, arah), dot(s.xy, lintang));
		vec2 q = vec2(dot(s.zw, arah), dot(s.zw, lintang));
		a = min(a, min(p, q));
		b = max(b, max(p, q));
	}
	a -= 0.24;
	b += 0.24;
	vec2 t = mix(a, b, VERTEX.xz * 0.5 + 0.5) * step(0.01, kaki.z);
	tanah = arah * t.x + lintang * t.y;
	float h = sin(0.83 * tanah.x + 1.3) * cos(0.97 * tanah.y - 0.4) * 0.6 + sin(1.9 * tanah.x - 0.7 * tanah.y) * 0.25 + sin(0.45 * tanah.x + 1.6 * tanah.y + 2.0) * 0.15;
	h *= medan * 0.022 * smoothstep(22.5, 20.0, abs(tanah.x)) * smoothstep(12.5, 10.5, abs(tanah.y));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(tanah.x, MODEL_MATRIX[3].y + 0.016 + h, tanah.y, 1.0);
}

// jarak ke siluet badan, negatif di dalamnya
float siluet(int badan, int jenis, vec2 p) {
	float d = 10.0;
	for (int i = 0; i < 10; i++) {
		vec4 s = ruas[badan * 10 + i];
		vec2 pa = p - s.xy;
		vec2 ba = s.zw - s.xy;
		float t = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
		vec2 r = TEBAL[jenis * 10 + i];
		float e = length(pa - ba * t) - mix(r.x, r.y, t);
		float k = max(0.05 - abs(d - e), 0.0);      // sambungan dilebur halus
		d = min(d, e) - k * k * 5.0;
	}
	return d;
}

void fragment() {
	float d = siluet(siapa.x, int(kaki.w + 0.5), tanah);
	float tinggi = max(dot(tanah - kaki.xy, arah) * landai, 0.0);
	float lembut = max(0.012 + 0.024 * tinggi, fwidth(d) * 0.75);
	float a = (1.0 - smoothstep(-lembut, lembut, d)) * kaki.z;
	if (a < 0.004) {
		discard;
	}
	float dulu = 0.0;
	for (int i = 1; i < 4; i++) {
		if (siapa[i] >= 0) {
			dulu = max(dulu, 1.0 - smoothstep(-lembut, lembut, siluet(siapa[i], 0, tanah)));
		}
	}
	ALBEDO = vec3(0.02, 0.025, 0.05);
	ALPHA = 1.0 - (1.0 - pekat * max(a, dulu)) / (1.0 - pekat * dulu);
}
