shader_type spatial;
// Bangunan dan perabot: warna dari titik, bahan dari susunan tekstur (UV.x = nomor bahan),
// ditempel menurut arah permukaan di dunia jadi tidak perlu UV per benda.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2DArray warna_bahan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rupa_bahan : filter_linear_mipmap, repeat_enable;
uniform float dalam_gedung = 0.0;

#include "res://shaders/gedung.gdshaderinc"
varying vec3 wp;
varying vec3 wn;
varying flat float lapis;
varying flat float rapi;      // UV.y: 1 = cat minyak, keramik, plastik; tidak kusam dan tidak berpori

const float ukuran[8] = float[](3.4, 4.0, 2.3, 1.25, 1.6, 2.2, 0.9, 2.0);
const float kuat[8] = float[](0.8, 0.8, 1.5, 1.0, 1.1, 0.9, 1.5, 0.6);

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lapis = UV.x;
	rapi = UV.y;
}

void fragment() {
	int b = int(lapis + 0.5);
	vec3 n = normalize(wn);
	vec3 a = abs(n);
	vec2 uv;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 s = vec3(0.0, -1.0, 0.0);
	if (b == 2 || a.y > max(a.x, a.z)) {
		// genteng selalu menghadap ke bawah lereng, ke arah mana pun rumahnya diputar
		if (b == 2) {
			vec2 h = dot(n.xz, n.xz) > 0.0004 ? normalize(n.xz) : vec2(0.0, 1.0);
			uv = vec2(dot(wp.xz, vec2(-h.y, h.x)), dot(wp.xz, h));
			t = vec3(-h.y, 0.0, h.x);
			s = vec3(h.x, 0.0, h.y);
		} else {
			float turun = n.z < 0.0 ? -1.0 : 1.0;
			uv = vec2(wp.x, wp.z * turun);
			s = vec3(0.0, 0.0, turun);
		}
	} else if (a.x > a.z) {
		uv = vec2(wp.z, -wp.y);
		t = vec3(0.0, 0.0, 1.0);
	} else {
		uv = vec2(wp.x, -wp.y);
	}
	uv /= ukuran[b];
	vec3 r = texture(rupa_bahan, vec3(uv, float(b))).rgb;
	vec3 c = lurus4(texture(warna_bahan, vec3(uv, float(b)))).rgb;
	if (b == 6) {      // serat tanah ditumpuk dari dua arah: satu arah saja tampak seperti kulit kayu
		c = mix(c, lurus4(texture(warna_bahan, vec3(uv.yx * 0.73 + 0.37, 6.0))).rgb, 0.5);
	}
	c = mix(c, vec3(0.214), rapi);
	vec2 m = (r.rg - 0.5) * 2.0 * kuat[b] * (1.0 - rapi * 0.9);
	n = normalize(n + t * m.x + s * m.y);
	// cat pudar kena matahari dan hujan
	vec3 cat = COLOR.rgb;
	float l = dot(cat, vec3(0.3, 0.6, 0.1));
	cat = mix(vec3(l), cat, 0.82) * 0.86;
	c = min(cat * c * 4.67, vec3(0.92));
	// noda tanah di kaki tembok dan jelaga di bawah atap
	if (b == 0) {
		float kotor = lurus4(texture(warna_bahan, vec3(wp.xz * 0.11 + wp.y * 0.07, 1.0))).rgb.g * 3.0;
		c = mix(c, c * vec3(0.52, 0.45, 0.38), clamp((0.75 * kotor - wp.y * 1.7) * (1.0 - dalam_gedung) * (1.0 - rapi), 0.0, 0.8));
	}
	if (dalam_gedung < 0.5) {
		// kotoran tiga arah yang sama untuk semua benda: tanah di kaki, debu di permukaan mendatar, lelehan hujan di dinding
		vec3 bb = pow(a, vec3(4.0));
		bb /= bb.x + bb.y + bb.z;
		vec3 kd = vec3(lurus4(texture(warna_bahan, vec3(wp.zy * vec2(0.55, 0.12), 1.0))).g, lurus4(texture(warna_bahan, vec3(wp.xz * 0.4, 1.0))).g, lurus4(texture(warna_bahan, vec3(wp.xy * vec2(0.55, 0.12), 1.0))).g);
		float nd = clamp((dot(kd, bb) - 0.36) * 4.0, 0.0, 1.0) * (1.0 - rapi * 0.85);
		float kaki = clamp(1.0 - wp.y / 0.7, 0.0, 1.0);
		c = mix(c, vec3(0.22, 0.155, 0.10), kaki * kaki * (0.25 + 0.5 * nd));
		c *= 1.0 - 0.30 * nd * (1.0 - bb.y);
		c = mix(c, vec3(0.27, 0.21, 0.15), 0.22 * nd * bb.y);
	}
	if (dalam_gedung > 0.5) {
		c *= gelap_tribun(wp);
	}
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz);
	ROUGHNESS = mix(r.b, 0.42, rapi);
	SPECULAR = b == 4 || b == 7 ? 0.5 : 0.25 + 0.2 * rapi;
	ALBEDO = balik(ALBEDO);
}
