shader_type spatial;
// Hamparan daerah di luar kampung cerita: sawah berpetak dan pekarangan, digambar dari peta lahan 16 meter.
// Satu bidang untuk seluruh kecamatan; semua lapis dari posisi dunia, jadi tidak ada potongan yang perlu dimuat.
render_mode specular_schlick_ggx, diffuse_burley;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D petak : filter_linear, repeat_disable;      // 0 sawah, 1 pekarangan (nilai asli 0..255)
uniform vec4 petak_di;                                         // x0, z0, 1/lebar, 1/dalam (meter)
uniform sampler2D acak : filter_nearest, repeat_enable;        // 64x64, sama dengan yang dibaca hampar.gd
uniform vec2 putar_sawah = vec2(1.0, 0.0);                     // cos, sin
uniform vec3 warna_tanah : source_color = vec3(0.53, 0.445, 0.335);
uniform sampler2D halus_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D retak : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D langit : source_color, filter_linear_mipmap, repeat_enable;

varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec4 rt = texture(retak, p / 11.0);
	vec3 h1 = lurus4(texture(halus_a, p / 2.6)).rgb;
	vec3 h2 = lurus4(texture(halus_a, p.yx / 6.7 + 0.37)).rgb;
	vec3 butir = mix(vec3(1.0), h1 * h2 * 4.67, 0.6);
	float besar = texture(retak, p / 83.0).b;
	// pekarangan: tanah kampung yang diselingi rumput, sama dengan lantai kampung cerita
	vec3 c = lurus(warna_tanah) * butir * (0.72 + 0.55 * rt.b);
	float rumput = smoothstep(0.48, 0.64, rt.b * 0.4 + rt.a * 0.4 + besar * 0.22);
	c = mix(c, vec3(0.115, 0.13, 0.035) * (0.4 + 3.0 * h1.g), rumput * 0.8);
	float kasar = 0.96;
	float l = texture(petak, (p - petak_di.xy) * petak_di.zw).r * 255.0;
	float sawah = 1.0 - smoothstep(0.30, 0.55, l + (rt.b - 0.5) * 0.35);
	vec3 pancar = vec3(0.0);
	if (sawah > 0.001) {
		vec2 q = vec2(p.x * putar_sawah.x - p.y * putar_sawah.y, p.x * putar_sawah.y + p.y * putar_sawah.x);
		float baris = floor(q.y / 26.0);
		float gx = q.x / 52.0 + texelFetch(acak, ivec2(int(baris) & 63, 63), 0).r;
		float kolom = floor(gx);
		vec2 f = vec2(fract(gx) * 52.0, q.y - baris * 26.0);
		float tepi = min(min(f.x, 52.0 - f.x), min(f.y, 26.0 - f.y));
		float umur = texelFetch(acak, ivec2(int(kolom) & 63, int(baris) & 63), 0).r;
		// baris tanam memudar sebelum jadi lebih kecil dari satu piksel
		float lebar = max(fwidth(q.x), fwidth(q.y));
		float larik = sin(q.x * 8.98) * sin(q.y * 8.98);
		larik *= 0.6 * (1.0 - smoothstep(0.06, 0.22, lebar));
		vec3 hijau = mix(vec3(0.085, 0.135, 0.032), vec3(0.135, 0.175, 0.045), smoothstep(0.30, 0.62, umur));
		vec3 padi = mix(hijau, vec3(0.30, 0.225, 0.075), step(0.76, umur));
		// dari dekat yang tampak di sela rumpun tanah basahnya; dari jauh menyatu jadi warna daunnya
		padi = mix(vec3(0.075, 0.062, 0.035), padi, smoothstep(6.0, 34.0, -VERTEX.z) * 0.75 + 0.25);
		padi *= (0.62 + 0.55 * rt.b + 0.22 * besar) * (1.0 + 0.45 * larik);
		float genang = 1.0 - step(0.24, umur);      // baru ditanami: air di sela bibit
		if (genang > 0.5) {
			vec3 lumpur = vec3(0.085, 0.066, 0.038) * (0.7 + 0.6 * rt.b);
			float bibit = 0.30 + 0.35 * max(larik, 0.0);
			padi = mix(lumpur, hijau * 0.8, bibit);
			vec3 posisi = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
			vec3 v = normalize(posisi - CAMERA_POSITION_WORLD);
			vec3 r = reflect(v, normalize(vec3((rt.r - 0.2) * 0.03, 1.0, (h1.g - 0.21) * 0.05)));
			vec2 uv = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(abs(r.y), 0.0, 1.0)) / PI);
			float fres = 0.04 + 0.90 * pow(1.0 - clamp(-v.y, 0.0, 1.0), 4.0);
			pancar = lurus4(textureLod(langit, uv, 3.0)).rgb * fres * 0.8 * (1.0 - bibit) * sawah;
			kasar = mix(kasar, 0.35, 0.6 * sawah);
		}
		// pematang: tanah berumput selebar langkah
		float pm = 1.0 - smoothstep(0.42, 0.62 + lebar, tepi + (rt.a - 0.5) * 0.3);
		pm *= 1.0 - smoothstep(0.5, 1.6, lebar);
		vec3 tanggul = mix(vec3(0.20, 0.15, 0.08), vec3(0.13, 0.16, 0.04), 0.35 + 0.65 * rt.a) * (0.6 + 1.8 * h1.g);
		padi = mix(padi, tanggul, pm);
		pancar *= 1.0 - pm;
		c = mix(c, padi, sawah);
	}
	ALBEDO = balik(c);
	EMISSION = balik(pancar);
	ROUGHNESS = kasar;
	SPECULAR = 0.25;
}
