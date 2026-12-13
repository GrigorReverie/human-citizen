// Greybox water drawn flat, like the rest of the painted world: one colour, a lighter shallow band and
// a crisp waterline at the shore, ring lines from the captain and the rain, wind dashes. No 3D waves.
// Stand-in for ponds until the biome work brings its own water; any water shader can use the include.
// Opaque (murky water): a wader is cut off at the waterline, and the thin-line pass stays clean.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/light_common.gdshaderinc"
#include "res://fx/shaders/fx_water.gdshaderinc"

uniform vec4 water_col : source_color = vec4(0.17, 0.33, 0.38, 1.0);
uniform vec4 shallow_col : source_color = vec4(0.33, 0.5, 0.5, 1.0);
// optional shore: an oval basin (centre xz, radii xz) and how deep it is; leave radii 0 for none
uniform vec4 shore = vec4(0.0);
uniform float shore_depth = 1.0;
uniform float surface_y = 0.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	vec3 base = water_col.rgb;
	float edge = 0.0;
	if (shore.z > 0.0) {
		float r = length((p - shore.xy) / shore.zw);
		float bed = -shore_depth * (1.0 - smoothstep(0.35, 1.0, r));
		float depth = surface_y - bed;
		// two flat tones: shallows and deep, a hard painted step between them
		float sh = 1.0 - smoothstep(0.3, 0.34, depth);
		base = mix(base, shallow_col.rgb, sh);
		// waterline: a pale lapping line where the water meets the bank, breathing in and out
		float lap = 0.03 + 0.012 * sin(fx_now * 1.3 + atan(p.y - shore.y, p.x - shore.x) * 6.0);
		edge = fx_line(depth - lap, 0.01);
	}
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	vec3 lit = paint_light(base, vec3(0.0, 1.0, 0.0), vis);
	vec3 col = fx_water_paint(p, base, lit);
	col = mix(col, mix(lit, vec3(0.95, 0.96, 0.94), 0.7), clamp(edge, 0.0, 1.0) * (1.0 - fx_ice));
	ALBEDO = col;
}
