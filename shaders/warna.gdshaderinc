// Vulkan memberi warna dan tekstur source_color dalam ruang linear dan menerima ALBEDO linear. OpenGL (HP tanpa Vulkan, dan
// mode aman) memberi dan menerima sRGB. lurus() dan balik() membuat hitungan di shader sama di keduanya; di Vulkan gratis.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 lurus(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}
vec4 lurus4(vec4 c) {
	return vec4(lurus(c.rgb), c.a);
}
vec3 balik(vec3 c) {
	return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0));
}
#else
#define lurus(c) (c)
#define lurus4(c) (c)
#define balik(c) (c)
#endif
