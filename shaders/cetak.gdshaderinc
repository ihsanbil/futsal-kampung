// Nomor, nama, tulisan dada, dan logo dicetak di kainnya sendiri, jadi ikut melengkung dan berlipat bersama kaus.
// Dipakai kain.gdshader dan jauh.gdshader; gambarnya dari scripts/cetak.gd: separuh kiri isi huruf, separuh kanan tepinya.
uniform sampler2D cetak : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D logo : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 cetak_isi : source_color = vec3(1.0);
uniform vec3 cetak_tepi : source_color = vec3(0.0);
uniform float cetak_ada = 0.0;
uniform float logo_ada = 0.0;

// diam: letak titik kain saat berdiri diam. Punggung 0,4 m persegi; tulisan dada memakai jalur kosong di bawah nomor.
vec3 cetak_kain(vec3 c, vec3 diam) {
	float depan = step(0.0, diam.z);
	vec2 uv = vec2(0.5 + diam.x * mix(-2.5, 2.5, depan), (1.50 - diam.y + 0.14 * depan) * 2.5);
	uv.x = clamp(uv.x, 0.01, 0.99) * 0.5;
	float boleh = cetak_ada * mix(1.0, step(0.864, uv.y), depan) * mix(1.0 - step(0.864, uv.y), 1.0, depan) * step(0.0, uv.y) * step(uv.y, 1.0) * step(0.02, abs(diam.z));      // di sisi badan gambarnya berganti, jadi tidak dicetak
	c = mix(c, lurus(cetak_tepi), texture(cetak, uv + vec2(0.5, 0.0)).r * boleh);
	c = mix(c, lurus(cetak_isi), texture(cetak, uv).r * boleh);
	vec2 ul = vec2(diam.x - 0.078, 1.385 - diam.y) / 0.078 + 0.5;
	vec4 l = lurus4(texture(logo, ul));
	vec2 dalam = step(abs(ul - 0.5), vec2(0.5));
	return mix(c, l.rgb, l.a * dalam.x * dalam.y * depan * logo_ada);
}
