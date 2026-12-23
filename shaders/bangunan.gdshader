shader_type spatial;
// Bangunan dan perabot: warna dari titik, bahan dari susunan tekstur (UV.x = nomor bahan),
// ditempel menurut arah permukaan di dunia jadi tidak perlu UV per benda.
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2DArray warna_bahan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rupa_bahan : filter_linear_mipmap, repeat_enable;
uniform float dalam_gedung = 0.0;

varying vec3 wp;
varying vec3 wn;
varying flat float lapis;

const float ukuran[8] = float[](3.4, 4.0, 2.3, 1.25, 1.6, 2.2, 0.9, 2.0);
const float kuat[8] = float[](0.8, 0.8, 1.5, 1.0, 1.1, 0.9, 1.5, 0.6);

// Penggambar cadangan (OpenGL) tidak mengubah susunan tekstur ke warna linear.
vec3 lurus(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(c, vec3(2.2));
#else
	return c;
#endif
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lapis = UV.x;
}

void fragment() {
	int b = int(lapis + 0.5);
	vec3 n = normalize(wn);
	vec3 a = abs(n);
	vec2 uv;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 s = vec3(0.0, -1.0, 0.0);
	if (b == 2 || a.y > max(a.x, a.z)) {
		float turun = n.z < 0.0 ? -1.0 : 1.0;      // genteng selalu menghadap ke bawah lereng
		uv = vec2(wp.x, wp.z * turun);
		s = vec3(0.0, 0.0, turun);
	} else if (a.x > a.z) {
		uv = vec2(wp.z, -wp.y);
		t = vec3(0.0, 0.0, 1.0);
	} else {
		uv = vec2(wp.x, -wp.y);
	}
	uv /= ukuran[b];
	vec3 r = texture(rupa_bahan, vec3(uv, float(b))).rgb;
	vec3 c = lurus(texture(warna_bahan, vec3(uv, float(b))).rgb);
	vec2 m = (r.rg - 0.5) * 2.0 * kuat[b];
	n = normalize(n + t * m.x + s * m.y);
	// cat pudar kena matahari dan hujan
	vec3 cat = COLOR.rgb;
	float l = dot(cat, vec3(0.3, 0.6, 0.1));
	cat = mix(vec3(l), cat, 0.82) * 0.86;
	c = min(cat * c * 4.67, vec3(0.92));
	// noda tanah di kaki tembok dan jelaga di bawah atap
	if (b == 0) {
		float kotor = lurus(texture(warna_bahan, vec3(wp.xz * 0.11 + wp.y * 0.07, 1.0)).rgb).g * 3.0;
		c = mix(c, c * vec3(0.52, 0.45, 0.38), clamp((0.75 * kotor - wp.y * 1.7) * (1.0 - dalam_gedung), 0.0, 0.8));
	}
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz);
	ROUGHNESS = r.b;
	SPECULAR = b == 4 || b == 7 ? 0.5 : 0.25;
}
