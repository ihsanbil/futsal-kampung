shader_type spatial;
// Kulit manusia: foto kulit dua nada dicampur, pori dari peta normal, cahaya merembes di bawah permukaan
// (merah di batas bayangan, tembus di telinga, hidung, dan jari), berminyak di dahi dan hidung, pantulan langit di tepi.
// Warna titik: r bayangan sudut, g tipisnya daging, b minyak.
render_mode specular_schlick_ggx;
#include "res://shaders/warna.gdshaderinc"

uniform sampler2D terang : source_color, filter_linear_mipmap;
uniform sampler2D gelap : source_color, filter_linear_mipmap;
uniform sampler2D pori : hint_normal, filter_linear_mipmap;
uniform float nada = 0.4;        // 0 terang, 1 gelap
uniform vec3 rona : source_color = vec3(1.0);
uniform float keringat = 0.35;

varying float tipis;

void vertex() {
	tipis = COLOR.g;
}

void fragment() {
	vec3 c = mix(lurus4(texture(terang, UV)).rgb, lurus4(texture(gelap, UV)).rgb, nada) * lurus(rona);
	float t = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(vec3(t), c, 0.92);
	ALBEDO = c;
	NORMAL_MAP = texture(pori, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	float basah = clamp(COLOR.b * 0.8 + keringat * 0.5, 0.0, 1.0);
	ROUGHNESS = mix(0.62, 0.36, basah);
	SPECULAR = 0.42;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.25;
	// tepi menangkap cahaya langit, memisahkan badan dari latar
	float tepi = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = c * tepi * COLOR.r * vec3(0.30, 0.34, 0.40);
	ALBEDO = balik(ALBEDO);
	EMISSION = balik(EMISSION);
}

#define KULIT true
#define TIPIS tipis
#include "res://shaders/cahaya.gdshaderinc"
