shader_type spatial;
// Kain jersey, celana, kaus kaki. Lipatan dari peta normal pahatan (kain_n), anyaman dari kain.png.
// Motif digambar dari posisi istirahat titik: UV2 = x,y ; COLOR.r = z. COLOR.g bayangan sudut, COLOR.b seberapa bebas kain berkibar.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D kain : filter_linear_mipmap, repeat_enable;   // r lipatan, g anyaman, b lipatan lembut
uniform sampler2D lipatan : hint_normal, filter_linear_mipmap;
uniform vec3 warna : source_color = vec3(0.8, 0.1, 0.15);
uniform vec3 aksen : source_color = vec3(1.0, 0.8, 0.2);
uniform int bagian = 0;   // 0 jersey, 1 celana, 2 kaus kaki
uniform int motif = 0;    // 0 polos, 1 garis tegak, 2 selempang, 3 belah dua, 4 garis dada
instance uniform vec4 ayun = vec4(0.0);     // xyz kain tertinggal dari badan (ruang model), w deras angin
instance uniform float dekat : instance_index(4) = 1.0;         // 0 dari kamera laga: anyaman tidak terlihat, jadi tidak dihitung

varying vec3 diam;
varying float rompi;

void vertex() {
	diam = vec3(UV2.x, UV2.y, (COLOR.r - 0.5) * 0.4);
	float bebas = COLOR.b * COLOR.b;
	rompi = 0.0;
	if (motif == 5 && bagian == 0) {
		// rompi latihan: selapis kain longgar di luar kaus, menggantung lebar di bawah
		rompi = (1.0 - smoothstep(0.165, 0.185, abs(diam.x))) * (1.0 - step(0.5, COLOR.a));
		VERTEX += NORMAL * rompi * (0.010 + 0.022 * bebas);
		bebas *= 1.0 + 1.1 * rompi;
	}
	VERTEX += ayun.xyz * bebas;
	VERTEX += NORMAL * bebas * ayun.w * 0.012 * sin(TIME * 23.0 + diam.y * 34.0 + diam.x * 21.0 + diam.z * 17.0);
}

void fragment() {
	vec3 c = mix(vec3(dot(warna, vec3(0.3, 0.6, 0.1))), warna, 0.9) * 0.88 + 0.012;     // kain tidak pernah semurni cat layar
	float ax = abs(diam.x);
	if (bagian == 0) {
		float badan = 1.0 - step(0.215, ax);
		if (motif == 1) {
			c = mix(c, aksen, step(0.5, fract(diam.x * 11.0 + 0.25)) * badan);
		} else if (motif == 2) {
			float s = diam.y - 1.24 - diam.x * 1.15 * sign(diam.z + 0.01);
			c = mix(c, aksen, step(abs(s), 0.055) * badan);
		} else if (motif == 3) {
			c = mix(c, aksen, step(0.0, diam.x));
		} else if (motif == 5) {
			// aksen = warna kaus dalam; tepi rompi berpelipit gelap
			float leher = length(vec2(diam.x * 0.95, (diam.y - 1.50) * 0.62));
			float batas = max(ax - 0.150 - 0.02 * smoothstep(1.25, 1.05, diam.y), 0.092 - leher);
			vec3 r = c;
			c = mix(aksen * 0.9, vec3(0.03), smoothstep(0.012, 0.006, abs(batas)));
			c = mix(c, r, step(batas, -0.006));
			c *= 1.0 - 0.35 * smoothstep(0.05, 0.0, batas) * step(0.006, batas);
		} else if (motif == 4) {
			c = mix(c, aksen, step(abs(diam.y - 1.27), 0.045) * badan);
		}
		if (motif != 5) {
			c = mix(c, aksen, max(step(0.352, ax), step(0.6, COLOR.a)));      // ujung lengan dan kerah
		}
		c *= 1.0 - 0.22 * smoothstep(0.06, 0.0, abs(COLOR.a - 0.58));
	} else if (bagian == 1) {
		c = mix(c, aksen, step(0.12, ax) * step(abs(diam.z + 0.005), 0.016));
		c *= 1.0 - 0.18 * step(diam.y, 0.652) * step(0.647, diam.y);     // jahitan kelim
	} else {
		c = mix(c, aksen, step(0.405, diam.y));
	}
	vec2 uv = vec2(diam.x + diam.z * 0.8 * sign(diam.x), diam.y) * 14.0;
	if (dekat > 0.5) {
		c *= 0.93 + 0.14 * texture(kain, uv).g;
	}
	if (bagian == 2) {
		c *= 0.88 + 0.12 * smoothstep(-0.6, 0.6, sin(atan(diam.x - sign(diam.x) * 0.13, diam.z + 0.03) * 40.0));      // rajutan
	} else {
		vec3 n = texture(lipatan, UV).rgb;
		NORMAL_MAP = n;
		NORMAL_MAP_DEPTH = bagian == 0 ? 1.7 : 1.3;
		c *= clamp(1.0 - 1.1 * length(n.xy - 0.5), 0.7, 1.0);      // lekuk lipatan lebih gelap
	}
	if (!FRONT_FACING) {
		c *= 0.4;
	}
	ALBEDO = c;
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	RIM = 0.18;
	RIM_TINT = 0.7;
}
