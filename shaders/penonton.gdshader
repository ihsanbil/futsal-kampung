shader_type spatial;
// Penonton: satu orang satu lembar gambar (tools/foto_warga.gd) yang selalu menghadap kamera, jadi ribuan orang tetap ringan.
// COLOR = warna baju, INSTANCE_CUSTOM: r siapa, g sikap, b terang, a fase. duduk: arena; berdiri: pinggir lapangan kampung.
render_mode unshaded, cull_disabled, shadows_disabled, alpha_to_coverage;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D orang : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D topeng : filter_linear_mipmap, repeat_disable;
uniform float riuh = 0.0;     // 0 tenang, 1 berdiri semua dan angkat tangan
uniform float gerak = 1.0;    // 0 diam (hemat CPU atau mutu sederhana): sikap riuh tetap, goyang dan lompat mati
uniform vec3 cahaya : source_color = vec3(1.0);
uniform float duduk = 1.0;
uniform float gedung = 0.0;
#include "res://shaders/gedung.gdshaderinc"
varying flat vec3 baju;
varying flat float terang;

void vertex() {
	float fase = INSTANCE_CUSTOM.a;
	float s = clamp(riuh * (0.55 + 0.9 * INSTANCE_CUSTOM.g) + 0.10 * sin(TIME * 0.35 + fase * 40.0), 0.0, 1.0);
	float cepat = 6.0 + 3.0 * fract(fase * 7.1);
	float irama = sin(TIME * cepat + fase * 6.283);
	float baris = duduk > 0.5 ? (fase > 0.5 ? 1.0 : 0.0) : (fract(fase * 5.3) > 0.7 ? 7.0 : 2.0);
	float lompat = 0.0;
	if (s > 0.62) {
		baris = gerak < 0.5 ? 5.0 : (irama > -0.25 ? 5.0 : 6.0);      // tangan terangkat lalu ditarik
		lompat = max(0.0, irama) * 0.16 * s * step(0.45, fract(fase * 3.7)) * gerak;
	} else if (s > 0.42) {
		baris = gerak < 0.5 ? 3.0 : (sin(TIME * cepat * 2.1 + fase * 31.0) > 0.1 ? 3.0 : 4.0);      // tepuk tangan
	}
	vec3 pos = MODEL_MATRIX[3].xyz;
	float besar = length(MODEL_MATRIX[1].xyz);
	vec3 ke = INV_VIEW_MATRIX[3].xyz - pos;
	vec3 kanan = normalize(vec3(ke.z, 0.0, -ke.x));
	float goyang = (sin(TIME * 1.1 + fase * 20.0) * 0.03 + irama * 0.05 * s) * gerak;
	vec3 w = pos + (kanan * (VERTEX.x + goyang * VERTEX.y) + vec3(0.0, VERTEX.y + lompat, 0.0)) * besar;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	float hadap = fract(fase * 13.0) > 0.5 ? 1.0 - UV.x : UV.x;
	UV = vec2((floor(INSTANCE_CUSTOM.r * 15.99) + mix(0.02, 0.98, hadap)) / 16.0, (baris + mix(0.01, 0.99, UV.y)) / 8.0);
	baju = COLOR.rgb;
	terang = INSTANCE_CUSTOM.b * mix(0.62, 1.0, smoothstep(0.1, 0.9, VERTEX.y));
	if (gedung > 0.5) {
		terang *= gelap_tribun(pos) * 1.35;
	}
}

void fragment() {
	vec4 t = lurus4(texture(orang, UV));
	// makin kecil gambarnya makin tipis tepinya, jadi ambangnya ikut turun supaya orang jauh tidak bolong
	vec2 px = fwidth(UV * vec2(3072.0));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.22, clamp((max(px.x, px.y) - 1.0) / 3.0, 0.0, 1.0));
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(3072.0);
	vec3 c = t.rgb / max(t.a, 0.3);
	c = mix(c, c * baju * 1.6, clamp(texture(topeng, UV).r / max(t.a, 0.3), 0.0, 1.0));
	ALBEDO = c * terang * lurus(cahaya);
	ALBEDO = balik(ALBEDO);
}
