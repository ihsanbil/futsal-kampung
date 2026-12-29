shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Satu sisi kartu. Sudut bulatnya dihitung di sini supaya tepinya halus di semua ukuran,
// dan pita cahayanya bergeser mengikuti miringnya kartu, seperti foil sungguhan.
uniform sampler2D gambar : source_color, filter_linear, repeat_disable;
uniform vec3 warna : source_color = vec3(1.0);
uniform float foil = 0.3;       // kuat pantulan
uniform float nyala = 0.0;      // kilat saat kartu terbuka
varying vec3 arah;
void vertex() {
	arah = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 c = texture(gambar, UV).rgb;
	vec2 p = (UV - 0.5) * vec2(300.0, 420.0);
	vec2 q = abs(p) - vec2(133.0, 193.0);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 17.0;
	float hadap = clamp(abs(arah.z), 0.0, 1.0);
	c *= mix(0.42, 1.0, smoothstep(0.0, 0.85, hadap)) * (1.0 + arah.y * 0.25);
	float s = (UV.x - 0.5) + (UV.y - 0.5) * 0.6 + arah.x * 2.6 + arah.y * 1.4;
	float pita = exp(-pow((abs(s) - 1.05) * 5.0, 2.0)) + 0.55 * exp(-pow((abs(s) - 1.42) * 14.0, 2.0));
	vec3 pelangi = 0.5 + 0.5 * cos(6.2831 * (s * 0.9 + vec3(0.0, 0.33, 0.67)));
	c += (c * 0.9 + mix(vec3(1.0), warna, 0.5) * 0.16 + (pelangi - 0.5) * 0.22 * foil) * pita * foil * 0.8;
	float tepi = exp(-abs(d + 3.0) * 0.22);
	c += c * nyala * 0.9 + warna * nyala * (tepi * 0.8 + 0.10);
	ALBEDO = c;
	ALPHA = clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0);
}
