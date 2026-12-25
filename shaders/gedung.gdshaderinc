// Lampu gedung diarahkan ke lapangan: tribun makin ke belakang dan makin ke atas makin gelap, jadi mata tertarik ke permainan.
float gelap_tribun(vec3 w) {
	float jauh = length(max(abs(w.xz) - vec2(23.0, 12.6), vec2(0.0)));
	return mix(0.62, 0.16, smoothstep(0.0, 11.0, jauh + max(w.y - 1.0, 0.0) * 0.5)) + 0.38 * (1.0 - smoothstep(0.0, 1.2, jauh));
}
