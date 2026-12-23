shader_type spatial;
// Berkas cahaya di udara berdebu: lembar atau kerucut yang ditambahkan ke gambar, tanpa kabut bervolume.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 warna = vec3(0.1);
uniform bool silau = false;      // lingkaran silau di lampu, selalu menghadap kamera

void vertex() {
	if (silau) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	float a;
	if (silau) {
		vec2 q = (UV - 0.5) * 2.0;
		float r = length(q);
		a = pow(max(0.0, 1.0 - r), 3.0) + 0.35 * exp(-abs(q.y) * 38.0) * pow(max(0.0, 1.0 - abs(q.x)), 2.0);
	} else if (COLOR.r > 0.5 && COLOR.g < 0.5) {
		a = pow(1.0 - UV.y, 1.6) * pow(abs(dot(NORMAL, VIEW)), 1.5);      // kerucut: pudar ke bawah dan di tepinya
	} else {
		float x = abs(UV.x - 0.5) * 2.0;
		a = (1.0 - x * x) * smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
		a *= 0.7 + 0.3 * sin(UV.x * 19.0 + TIME * 0.15);
	}
	ALBEDO = warna * a;
}
