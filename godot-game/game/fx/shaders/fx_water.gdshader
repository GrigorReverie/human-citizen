// Greybox water surface that reacts to the captain, the rain and the wind (see fx_water.gdshaderinc).
// Stand-in for ponds until the biome work brings its own water; any water shader can use the include.
// Opaque (murky water): a wader is cut off at the waterline, and the thin-line pass stays clean.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/light_common.gdshaderinc"
#include "res://fx/shaders/fx_water.gdshaderinc"

uniform vec4 water_col : source_color = vec4(0.07, 0.16, 0.19, 1.0);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 w = fx_water_waves(wp.xz);
	vec3 n = normalize(vec3(-w.x, 1.0, -w.y));
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	vec3 base = mix(water_col.rgb, vec3(0.82, 0.87, 0.92), fx_ice * 0.75);
	vec3 col = paint_light(base, n, vis);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	vec3 r = reflect(-sun_dir, n);
	float spec = pow(max(dot(r, v), 0.0), 48.0) * vis;
	float tilt = dot(w.xy, normalize(sun_dir.xz + vec2(1e-4)));
	col += sky_color.rgb * (0.04 + clamp(tilt * 2.0, -0.1, 0.55));
	col += sun_color.rgb * spec * 0.6 + sky_color.rgb * w.z * 0.45;
	ALBEDO = col;
}
