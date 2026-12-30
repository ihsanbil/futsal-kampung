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
uniform sampler2D jambang : filter_linear_mipmap;
uniform sampler2D alis : filter_linear_mipmap;
uniform float tebal = 0.0;              // lebatnya alis di atas alis yang ada di foto kulit
uniform vec3 bulu = vec3(0.0);          // tebal kumis, jenggot, cambang
uniform vec3 warna_bulu : source_color = vec3(0.05, 0.04, 0.035);

varying float tipis;

void vertex() {
	tipis = COLOR.g;
}

void fragment() {
	vec3 muda = lurus4(texture(terang, UV)).rgb;
	float cukur = 1.0 - smoothstep(0.03, 0.12, muda.r);      // rambut cepak dan alis tidak mengilap seperti kulit
	vec3 c = mix(muda, lurus4(texture(gelap, UV)).rgb, nada) * lurus(rona);
	float t = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(vec3(t), c, 0.92);
	float jb = clamp(dot(texture(jambang, UV).rgb, bulu), 0.0, 1.0);
	jb = max(jb, texture(alis, UV).r * tebal);
	c = mix(c, lurus(warna_bulu) * 0.8, jb);
	ALBEDO = c;
	NORMAL_MAP = texture(pori, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	float basah = clamp(COLOR.b * 0.8 + keringat * 0.5, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.66, 0.42, basah), 0.78, max(jb, cukur));
	SPECULAR = 0.36 - 0.24 * cukur;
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
