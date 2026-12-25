// Letak titik di balik lantai cermin. Kedalamannya ditaruh tepat di atas permukaan lantai, dengan selisih beberapa milimeter
// menurut jauhnya di dalam cermin supaya bagian badan yang depan tetap menutupi yang belakang.
vec3 balikkan(vec3 w) {
	return vec3(w.x, -max(w.y, 0.0) - 0.002, w.z);
}

vec4 di_lantai(vec3 w, vec3 mata, mat4 layar) {
	vec3 kena = mata + (w - mata) * clamp((mata.y - 0.02) / max(mata.y - w.y, 0.001), 0.0, 1.0);
	vec4 a = layar * vec4(w, 1.0);
	vec4 b = layar * vec4(kena, 1.0);
	a.z = mix(b.z / b.w * a.w, a.z, 0.008);
	return a;
}
