shader_type spatial;
// Sebelum pantulan diwarnai (pantul.gdshader): menandai permukaan terdepannya saja, tanpa warna, supaya tidak tembus pandang.
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/cermin.gdshaderinc"

void vertex() {
	vec3 w = balikkan((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	POSITION = di_lantai(w, INV_VIEW_MATRIX[3].xyz, PROJECTION_MATRIX * VIEW_MATRIX);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
