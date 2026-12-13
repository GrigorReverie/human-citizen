// Greybox plants for the effects range: grass tufts and bushes that sway a little in the wind and react to the
// engine blast (fx_wash.gdshaderinc), the same way the Halden kit plants do.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled, depth_draw_always, blend_mix;   // drawn after the thin-line pass, like the kit plants (blades would turn into black specks)
#include "res://shaders/light_common.gdshaderinc"
#include "res://fx/shaders/fx_wash.gdshaderinc"

uniform float give = 1.0;
uniform float lift = 0.4;
varying vec3 wp;
varying vec3 vc;
varying vec3 wn;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 w = VERTEX;
	float h = max(w.y - base.y, 0.0);
	float ph = base.x * 0.37 + base.z * 0.53;
	w.xz += vec2(0.6, 0.3) * sin(TIME * 1.3 + ph) * 0.03 * h * give;
	w = fx_wash_move(w, base, h, give);
	VERTEX = w;
	wp = w;
	vc = COLOR.rgb;
	wn = NORMAL;
}

void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) n = -n;
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.5));
	float vis = sun_visibility(wp + vec3(0.0, lift, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	vec3 lit = paint_light(vc, n, vis);
	vec3 vdir = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	float rim = 1.0 - smoothstep(-0.2, 0.35, dot(normalize(wn) * (FRONT_FACING ? 1.0 : -1.0), vdir));
	ALBEDO = mix(lit, lit * vec3(0.6, 0.5, 0.5), rim * 0.35);
	ALPHA = 1.0;
}
