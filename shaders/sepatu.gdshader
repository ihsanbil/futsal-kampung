shader_type spatial;
// Sepatu dari tools/bikin_sepatu.py: panel, jahitan, dan warnanya di satu gambar, lekuk dan kasarnya di gambar kedua.
render_mode specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"
#include "res://shaders/kain.gdshaderinc"

uniform sampler2D isi : filter_linear_mipmap_anisotropic;
uniform sampler2D lekuk : filter_linear_mipmap_anisotropic;
uniform float ada_lekuk = 0.0;      // setelan Rendah: gambar kedua tidak dimuat
uniform vec3 warna : source_color = vec3(1.0);
uniform vec3 aksen : source_color = vec3(1.0);
uniform int pola = 0;
uniform int sol = 0;

void fragment() {
	ALBEDO = balik(warna_sepatu(texture(isi, UV), lurus(warna), lurus(aksen), pola, sol, UV));
	vec3 l = mix(vec3(0.5), texture(lekuk, UV).rgb, ada_lekuk);
	NORMAL_MAP = vec3(l.rg, 1.0);
	ROUGHNESS = l.b;
	SPECULAR = 0.45;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.4;
}
