// Rain on the land (weather round 2, 12-29): shared by the darkening pass and the pass that draws water and drops.
#include "res://pixel/fx/storm_common.gdshaderinc"

uniform sampler2D kmap : filter_linear, repeat_disable;     // r forest, g water depth / 2, b rock, a path
uniform float rain = 0.0;           // drops falling now, 0..1
uniform float soak = 0.0;           // how wet the land is, 0..1
uniform float creek_up = 0.0;       // m the creek stands higher
uniform float over = 0.0;           // clouds closed
uniform float flash = 0.0;
uniform float view_m = 50.0;

vec3 world_at(vec2 uv, mat4 ip, mat4 iv, out vec3 pv) {
	vec4 v = ip * vec4(vec3(uv, textureLod(depth_tex, uv, 0.0).r) * 2.0 - 1.0, 1.0);
	pv = v.xyz / v.w;
	return (iv * vec4(pv, 1.0)).xyz;
}

// water standing in the level hollows, 0..1 (its rim is the .0 - .3 part)
float puddle(vec2 xz, vec4 k) {
	if (soak < 0.12) {
		return 0.0;
	}
	vec2 cs = rect.zw / vec2(textureSize(hmap, 0));
	ivec2 i = ivec2(floor((xz - rect.xy) / cs));
	float h = h_at(i);
	float slope = length(vec2(h_at(i + ivec2(1, 0)) - h_at(i - ivec2(1, 0)), h_at(i + ivec2(0, 1)) - h_at(i - ivec2(0, 1)))) / (2.0 * cs.x);
	float flat_k = 1.0 - smoothstep(0.03, 0.14, slope);
	float n = nz(xz / 37.0) * 0.42 + nz(vec2(xz.x * 0.8 - xz.y * 0.6, xz.x * 0.6 + xz.y * 0.8) / 14.3 + 0.37) * 0.42 + nz(xz / 419.0) * 0.16;
	n += 0.05 * k.a - 0.10 * k.b - 0.05 * k.r;
	float thr = mix(0.86, 0.69, soak) + (1.0 - flat_k) * 0.5;
	return smoothstep(thr, thr + 0.045, n) * (1.0 - smoothstep(0.0, 0.03, k.g));
}

float creek_z(float x) {
	return 205.0 + 70.0 * sin(x / 340.0 + 0.6) + 28.0 * sin(x / 97.0 + 2.0);
}

// the creek's water depth here (m) as it stands now (ValleyMap.water with the bank moved out as it comes up)
float creek_at(vec2 xz) {
	float dc = abs(xz.y - creek_z(xz.x));
	float w = (1.0 - smoothstep(2.0, 7.5 + 2.0 * sin(xz.x * 0.03) + creek_up * 9.0, dc)) * (0.9 + creek_up);
	return xz.x > -590.0 && xz.x < 2900.0 ? w : 0.0;
}
