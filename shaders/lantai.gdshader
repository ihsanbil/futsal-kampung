shader_type spatial;
// Lantai lapangan: cat, garis, dan aus digambar per piksel supaya garis tetap tajam dari kamera mana pun.
render_mode specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"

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
uniform float gedung = 0.0;           // 1: pantulan papan iklan dan lampu atap, garis bangku cadangan
uniform bool memantul = true;
uniform float retak = 0.0;            // 1: semen tua yang retak dan terkelupas
uniform sampler2D retakan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tepi_luar = 100.0;      // di luar ini lantai beton gedung
uniform sampler2D iklan : source_color, filter_linear_mipmap, repeat_enable;

varying vec2 p;

float garis_di(float d, float w) {
	float a = fwidth(d) * 0.8 + 0.001;
	return 1.0 - smoothstep(w - a, w + a, abs(d));
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float n1 = texture(bising, p * 0.045).r;
	float n2 = texture(bising, p * 0.21 + 0.37).r;
	float n3 = texture(bising, p * 0.9).r;
	float di = retak > 0.0 ? 1.0 - smoothstep(0.35, 0.5, max(abs(p.x) - 20.0, abs(p.y) - 10.0) + (n2 - 0.5) * 0.5) : step(abs(p.x), 20.0) * step(abs(p.y), 10.0);
	vec2 q = vec2(20.0 - abs(p.x), max(0.0, abs(p.y) - 1.58));
	float dp = length(q) - 6.0;
	float dg = step(abs(p.x), 20.0) * step(abs(p.y), 10.0);
	vec3 c = mix(lurus(luar), mix(lurus(dalam), lurus(daerah), step(dp, 0.0)), di);
	c = mix(c, lurus(lingkar), step(length(p), 3.0) * di);
	if (kayu) {
		float papan = floor(p.y / 0.16);
		float acak = fract(sin(papan * 91.7 + floor(p.x / 2.6 + fract(papan * 0.37) * 3.0) * 37.3) * 4375.5);
		float serat = textureGrad(bising, vec2(p.x * 0.05 + acak * 3.0, p.y * 1.6), dFdx(p) * vec2(0.05, 1.6), dFdy(p) * vec2(0.05, 1.6)).r      /* tiap papan bergeser: tanpa ini sambungannya berbintik */;
		c *= 0.82 + 0.2 * acak + 0.22 * (serat - 0.5);
		float lp = fwidth(p.y / 0.16);
		float celah = 0.5 - abs(fract(p.y / 0.16) - 0.5);
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.03 + lp, celah)) * (0.03 / (0.03 + lp));
	} else {
		c *= 0.9 + 0.2 * n1;
	}
	// garis lapangan
	float l = 0.0;
	float w = 0.045;
	if (gedung > 0.5) {
		vec2 u = abs(p) - vec2(20.0 + tepi_luar, 10.0 + tepi_luar);
		c = mix(c, vec3(0.035, 0.045, 0.065) * (0.8 + 0.4 * n2), smoothstep(-0.02, 0.02, max(u.x, u.y)));
		// daerah bangku cadangan: garis putus di sisi dekat
		float bx = abs(p.x) - 7.5;
		float putus = step(fract(p.x * 1.25), 0.55);
		l = max(l, garis_di(p.y - 11.35, w) * step(abs(bx), 2.5) * putus);
		l = max(l, garis_di(abs(bx) - 2.5, w) * step(10.0, p.y) * step(p.y, 11.35));
	}
	vec2 b = abs(p) - vec2(20.0, 10.0);
	float kotak = max(b.x, b.y);
	l = max(l, garis_di(kotak, w));
	l = max(l, garis_di(p.x, w) * dg);
	l = max(l, garis_di(length(p) - 3.0, w));
	l = max(l, garis_di(dp, w) * dg);
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(p)));
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(vec2(abs(p.x) - 14.0, p.y))));
	l = max(l, 1.0 - smoothstep(0.1, 0.13, length(vec2(abs(p.x) - 10.0, p.y))));
	c = mix(c, lurus(garis), l * (1.0 - aus * 0.45 * smoothstep(0.45, 0.7, n2)));
	// cat mengelupas menampakkan semen
	float kupas = smoothstep(0.66, 0.78, n1 * 0.55 + n2 * 0.4 + n3 * 0.12) * aus;
	c = mix(c, lurus(dasar) * (0.85 + 0.3 * n3), kupas);
	// gelap di pinggir supaya mata tertarik ke tengah
	c *= 1.0 - 0.22 * smoothstep(9.0, 26.0, length(p * vec2(0.62, 1.0)));
	// butir semen, bekas gesekan sepatu, dan debu; dua ukuran supaya ulangannya tidak kelihatan
	vec3 t1 = lurus4(texture(warna_bahan, vec3(p / 3.7, 1.0))).rgb;
	vec3 t2 = lurus4(texture(warna_bahan, vec3(p.yx / 9.1 + 0.3, 1.0))).rgb;
	vec3 r1 = texture(rupa_bahan, vec3(p / 3.7, 1.0)).rgb;
	c *= mix(vec3(1.0), t1 * t2 * 21.8, kasar * 0.8);
	c = mix(c, vec3(0.30, 0.22, 0.15), kasar * 0.30 * smoothstep(0.42, 0.75, n2 * 0.6 + n1 * 0.4) * (1.0 - 0.6 * di));
	vec3 rt = vec3(0.0);
	if (retak > 0.0) {
		rt = texture(retakan, p / 11.0).rgb;
		vec2 s2 = texture(retakan, p.yx / 17.0 + 0.4).rg;
		float mk = di * retak;
		float petak = max(rt.g, s2.g * 0.8);
		c = mix(c, c * vec3(0.72, 0.66, 0.58) + vec3(0.03, 0.022, 0.014), petak * mk * 0.85);
		c *= 1.0 - 0.85 * max(rt.r, s2.r * 0.8) * mk;
		c *= mix(1.0, 0.78 + 0.44 * rt.b, retak);
		// tanah menutup pinggir semen tidak rata; rumput tipis di luar
		float batas = smoothstep(0.0, 1.0, (kotak + 0.0 - (n2 - 0.5) * 1.6 - 0.5) / 0.35);
		c = mix(c, mix(c, vec3(0.10, 0.14, 0.035) * (0.6 + 0.9 * n3), smoothstep(0.52, 0.66, n2 * 0.55 + n1 * 0.45)), batas * smoothstep(1.0, 3.0, kotak));
	}
	vec2 mr = (r1.rg - 0.5) * 2.0 * kasar * (0.7 + 0.9 * kupas);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(mr.x, 1.0, mr.y)), 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = clamp(mix(0.95, kilap, 1.0 - kupas) + (r1.b - 0.8) * 0.6 * kasar, 0.2, 1.0);
	SPECULAR = kayu ? 0.45 : 0.25;
	if (gedung > 0.5 && memantul) {
		// pantulan murah: sinar pantul dihitung ke bidang papan iklan dan ke deretan lampu atap
		vec3 dari = vec3(p.x, 0.0, p.y);
		vec3 v = normalize(dari - CAMERA_POSITION_WORLD);
		float gores = n1 * 0.5 + n3 * 0.5;
		vec3 r = normalize(vec3(v.x, -v.y, v.z));
		float fres = 0.05 + 0.95 * pow(1.0 - clamp(r.y, 0.0, 1.0), 4.0);
		vec3 pantul = vec3(0.0);
		float tz = (-12.2 - p.y) / min(r.z, -0.001);
		float y = r.y * tz;
		if (r.z < 0.0 && y < 1.6) {
			float g = floor(TIME / 9.0) + smoothstep(0.9, 1.0, fract(TIME / 9.0));
			float kabur = 5.0 + tz * 0.35;
			pantul += lurus4(textureLod(iklan, vec2((dari.x + r.x * tz + 22.0) / 29.4 + g / 6.0, 0.5), kabur)).rgb * (1.0 - smoothstep(0.5, 1.6, y)) * exp(-tz * 0.22) * 0.55;
		}
		float ta = 15.0 / max(r.y, 0.05);
		vec2 a = dari.xz + r.xz * ta;
		vec2 k = abs(fract(a / vec2(8.0, 7.0)) - 0.5) * vec2(8.0, 7.0);
		pantul += vec3(0.85, 0.93, 1.0) * (1.0 - smoothstep(0.0, 3.4, length(k * vec2(0.55, 1.0)))) * (1.0 - smoothstep(12.0, 26.0, abs(a.y))) * 0.35;
		EMISSION = pantul * fres * mix(1.0, 0.45, gores) * (1.0 - step(tepi_luar + 20.0, abs(p.x)) * 0.8);
	}
	ALBEDO = balik(ALBEDO);
	EMISSION = balik(EMISSION);
}
