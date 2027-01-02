// The captain under the water (Grigor 2026-12-13: "a little bit of transparency in the water, so he looks like he's
// floating and I don't lose him"). Second pass of the sprite: only what is below the surface (sink - under .. sink),
// tinted by the water and fading with depth, drawn over the opaque water. A thin pale line where the surface meets
// him. Writes no depth, so the outline pass draws no lines round the hidden legs.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never, depth_test_disabled;   // the water plane lies in front of his deeper parts: draw them anyway
#include "res://shaders/light_common.gdshaderinc"

uniform sampler2D col : source_color, filter_linear, repeat_disable;
uniform sampler2D nrm : filter_linear, repeat_disable;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 cells = vec4(0.0);   // a live body: where its slope picture lies beside the colour
uniform vec3 foot = vec3(0.0);
uniform float sink = 0.0;          // height of the water surface on him (m above the foot origin)
uniform float under = 0.0;         // how much of that is water (the rest, lower down, is mud or snow: stays hidden)
uniform float push = 0.7;
uniform vec3 shallow = vec3(0.36, 0.47, 0.36);   // the pond's middle and deep tones (seep look)
uniform vec3 deep = vec3(0.20, 0.32, 0.30);

void vertex() {
	vec3 to_cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	VERTEX += (vec4(to_cam * push, 0.0) * MODEL_MATRIX).xyz;
}

void fragment() {
	vec2 uv = frame.xy + UV * frame.zw;
	vec4 c = texture(col, uv);
	float h = -0.5 + texture(nrm, uv + cells.xy).b * 3.0;
	if (c.a < 0.5 || under < 0.01 || h >= sink || h < sink - under) {
		discard;
	}
	float d = sink - h;                                   // metres under the surface
	vec3 tint = mix(shallow, deep, smoothstep(0.25, 1.1, d));
	vec3 base = mix(c.rgb, tint, 0.3 + 0.5 * smoothstep(0.0, 0.9, d));
	float a = 0.7 * (1.0 - smoothstep(0.05, 0.95, d));   // the deeper under the surface, the less of him shows (gone by ~1 m)
	// the waterline across him: a thin pale line just under the surface
	float wl = 1.0 - smoothstep(0.012, 0.03, d);
	base = mix(base, vec3(0.86, 0.9, 0.84), wl * 0.75);
	a = max(a, wl * 0.85);
	vec3 wp = foot + vec3(0.0, sink, 0.0);
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = paint_light(base, vec3(0.0, 1.0, 0.0), vis) * cave_dim() + base * lamp_light(wp, vec3(0.0, 1.0, 0.0)) * 0.5;   // (the lamp reaches him through the water)
	ALPHA = a;
}
