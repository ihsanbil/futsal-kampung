shader_type canvas_item;
render_mode blend_add;
// Berkas cahaya lembut dari balik kartu istimewa: lebar dan terangnya tidak seragam, bergerak pelan.
uniform float rasio = 1.7778;
uniform vec2 pusat = vec2(0.5, 0.41);
uniform float laju = 1.0;
float acak(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float halus(float x, float ulang) {
	float i = floor(x), f = fract(x);
	return mix(acak(mod(i, ulang)), acak(mod(i + 1.0, ulang)), f * f * (3.0 - 2.0 * f));
}
void fragment() {
	vec2 p = (UV - pusat) * vec2(rasio, 1.0);
	float r = length(p);
	float a = (atan(p.y, p.x) / 6.28318 + 0.5);
	float t = TIME * laju;
	float s = halus(a * 26.0 + t * 0.35, 26.0) * 0.6 + halus(a * 61.0 - t * 0.5, 61.0) * 0.4;
	// Sambungan sudut di kiri disatukan dengan membaca derau yang berulang tepat satu putaran.
	s = smoothstep(0.42, 0.95, s);
	float jatuh = exp(-r * 2.3) * smoothstep(0.05, 0.30, r);
	COLOR = vec4(COLOR.rgb * s * jatuh * 1.9 * COLOR.a, 1.0);
}
