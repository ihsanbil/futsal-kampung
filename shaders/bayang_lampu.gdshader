shader_type spatial;
// Bayangan kapsul di gedung (lihat bayang.gd): tiap badan dijatuhkan dari empat deret lampu sekaligus, jadi di kaki bertumpuk
// gelap lalu menyebar tipis ke empat arah. Kartu grafis yang menghitung letaknya; skrip hanya mengirim ujung-ujung ruas badan.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float pekat = 0.3;
const vec3 LAMPU[4] = vec3[](vec3(-10.0, 13.0, -7.5), vec3(10.0, 13.0, -7.5), vec3(-10.0, 13.0, 7.5), vec3(10.0, 13.0, 7.5));
varying vec2 di;
varying flat vec2 ukur;         // panjang : tebal, kuat

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	float r = MODEL_MATRIX[2].x;
	vec3 l = LAMPU[int(UV2.x + 0.5)] + vec3(clamp(a.x, -14.0, 14.0) * 0.8, 0.0, clamp(a.z, -8.0, 8.0) * 0.5);
	vec3 d = normalize(a - l);
	float ta = max(a.y, 0.0);
	float tb = max(b.y, 0.0);
	vec2 qa = a.xz - d.xz / d.y * ta;
	vec2 qb = b.xz - d.xz / d.y * tb;
	if (distance(a, b) < 0.001) {
		vec2 v = d.xz * (r / -d.y) * 0.8;
		qa -= v;
		qb += v;
	}
	float t = min(ta, tb);
	r += 0.03 + 0.10 * clamp(t, 0.0, 1.5);      // lampunya lebar: makin tinggi makin kabur
	vec2 u = qb - qa;
	float p = length(u);
	u = p > 0.001 ? u / p : vec2(1.0, 0.0);
	float s = p * 0.5 + r;
	vec2 g = (qa + qb) * 0.5 + u * VERTEX.x * s + vec2(-u.y, u.x) * VERTEX.z * r;
	di = vec2(VERTEX.x * s / r, VERTEX.z);
	ukur = vec2(s / r, MODEL_MATRIX[2].z * clamp(1.0 - t * 0.45, 0.25, 1.0));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(g.x, 0.02, g.y, 1.0);
}

void fragment() {
	float d = length(vec2(max(abs(di.x) - (ukur.x - 1.0), 0.0), di.y));
	ALBEDO = vec3(0.012, 0.014, 0.028);
	ALPHA = (1.0 - smoothstep(0.05, 1.0, d)) * pekat * ukur.y;
}
