shader_type spatial;
// Lantai lapangan: cat, garis, dan aus digambar per piksel supaya garis tetap tajam dari kamera mana pun.
render_mode specular_schlick_ggx;

uniform sampler2D bising : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray warna_bahan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rupa_bahan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float kasar = 1.0;            // seberapa terasa butir semennya
uniform vec3 dalam : source_color;
uniform vec3 luar : source_color;
uniform vec3 daerah : source_color;
uniform vec3 lingkar : source_color;
uniform vec3 garis : source_color;
uniform vec3 dasar : source_color;   // semen di balik cat yang aus
uniform float aus = 0.5;
uniform bool kayu = false;
uniform float kilap = 0.7;

varying vec2 p;

float garis_di(float d, float w) {
	float a = fwidth(d) * 0.8 + 0.001;
	return 1.0 - smoothstep(w - a, w + a, abs(d));
}

// Penggambar cadangan (OpenGL) tidak mengubah susunan tekstur ke warna linear.
vec3 lurus(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(c, vec3(2.2));
#else
	return c;
#endif
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float n1 = texture(bising, p * 0.045).r;
	float n2 = texture(bising, p * 0.21 + 0.37).r;
	float n3 = texture(bising, p * 0.9).r;
	float di = step(abs(p.x), 20.0) * step(abs(p.y), 10.0);
	vec2 q = vec2(20.0 - abs(p.x), max(0.0, abs(p.y) - 1.58));
	float dp = length(q) - 6.0;
	vec3 c = mix(luar, mix(dalam, daerah, step(dp, 0.0)), di);
	c = mix(c, lingkar, step(length(p), 3.0) * di);
	if (kayu) {
		float papan = floor(p.y / 0.16);
		float acak = fract(sin(papan * 91.7 + floor(p.x / 2.6 + fract(papan * 0.37) * 3.0) * 37.3) * 4375.5);
		float serat = texture(bising, vec2(p.x * 0.05 + acak * 3.0, p.y * 1.6)).r;
		c *= 0.82 + 0.2 * acak + 0.22 * (serat - 0.5);
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.05, fract(p.y / 0.16)));
	} else {
		c *= 0.9 + 0.2 * n1;
	}
	// garis lapangan
	float l = 0.0;
	float w = 0.045;
	vec2 b = abs(p) - vec2(20.0, 10.0);
	float kotak = max(b.x, b.y);
	l = max(l, garis_di(kotak, w));
	l = max(l, garis_di(p.x, w) * di);
	l = max(l, garis_di(length(p) - 3.0, w));
	l = max(l, garis_di(dp, w) * di);
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(p)));
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(vec2(abs(p.x) - 14.0, p.y))));
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(vec2(abs(p.x) - 10.0, p.y))));
	c = mix(c, garis, l * (1.0 - aus * 0.45 * smoothstep(0.45, 0.7, n2)));
	// cat mengelupas menampakkan semen
	float kupas = smoothstep(0.66, 0.78, n1 * 0.55 + n2 * 0.4 + n3 * 0.12) * aus;
	c = mix(c, dasar * (0.85 + 0.3 * n3), kupas);
	// gelap di pinggir supaya mata tertarik ke tengah
	c *= 1.0 - 0.22 * smoothstep(9.0, 26.0, length(p * vec2(0.62, 1.0)));
	// butir semen, bekas gesekan sepatu, dan debu; dua ukuran supaya ulangannya tidak kelihatan
	vec3 t1 = lurus(texture(warna_bahan, vec3(p / 3.7, 1.0)).rgb);
	vec3 t2 = lurus(texture(warna_bahan, vec3(p.yx / 9.1 + 0.3, 1.0)).rgb);
	vec3 r1 = texture(rupa_bahan, vec3(p / 3.7, 1.0)).rgb;
	c *= mix(vec3(1.0), t1 * t2 * 21.8, kasar * 0.8);
	c = mix(c, vec3(0.30, 0.22, 0.15), kasar * 0.30 * smoothstep(0.42, 0.75, n2 * 0.6 + n1 * 0.4) * (1.0 - 0.6 * di));
	vec2 mr = (r1.rg - 0.5) * 2.0 * kasar * (0.7 + 0.9 * kupas);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(mr.x, 1.0, mr.y)), 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = clamp(mix(0.95, kilap, 1.0 - kupas) + (r1.b - 0.8) * 0.6 * kasar, 0.2, 1.0);
	SPECULAR = kayu ? 0.45 : 0.25;
}
