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
instance uniform float dekat : instance_index(4) = 1.0;      // 0 dari kamera laga: pori tidak terlihat, jadi tidak dihitung

varying float tipis;

void vertex() {
	tipis = COLOR.g;
}

void fragment() {
	vec3 c = mix(lurus4(texture(terang, UV)).rgb, lurus4(texture(gelap, UV)).rgb, nada) * lurus(rona);
	float t = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(vec3(t), c, 0.92);
	ALBEDO = c;
	if (dekat > 0.5) {
		NORMAL_MAP = texture(pori, UV).rgb;
		NORMAL_MAP_DEPTH = 0.9;
	}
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

void light() {
	float nl = dot(NORMAL, LIGHT);
	// merah merembes paling jauh melewati batas terang, biru paling sedikit
	vec3 w = vec3(0.34, 0.14, 0.07);
	vec3 d = clamp((vec3(nl) + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	// tembus dari belakang di bagian tipis
	float tembus = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.35)), 0.0, 1.0), 2.5) + 0.35 * clamp(-nl, 0.0, 1.0);
	DIFFUSE_LIGHT += vec3(1.0, 0.24, 0.10) * tembus * tipis * 0.75 * mix(ATTENUATION, 1.0, 0.35) * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS;
	float a2 = a * a;
	float k = nh * nh * (a2 - 1.0) + 1.0;
	float dist = a2 / (PI * k * k);
	float vis = 0.25 / mix(max(clamp(nl, 0.0, 1.0) * clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.02), 1.0, a);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(LIGHT, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += dist * vis * f * clamp(nl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
