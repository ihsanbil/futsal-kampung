shader_type canvas_item;
// Contoh motif jersey di menu, rumusnya sama dengan yang dipakai di lapangan.
#include "res://shaders/kain.gdshaderinc"
uniform vec3 warna : source_color = vec3(0.8, 0.1, 0.1);
uniform vec3 aksen : source_color = vec3(1.0, 0.8, 0.1);
uniform int motif = 0;
void fragment() {
	vec3 diam = vec3((UV.x - 0.5) * 0.44, 1.47 - UV.y * 0.44, 0.1);
	COLOR.rgb = warna_kain(warna, aksen, 0, motif, diam, 0.0);
}
