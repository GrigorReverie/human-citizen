// Shared painted light for kit pieces: the full plant meshes (kit_body) and their painted cards (kit_card) use the
// same function, so a plant looks the same whether it is drawn as a mesh or as a card (performance round 1).
#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"

uniform float wet_dark = 0.3;

// vc = paint as stored (vertex colour), n = normal, wp = world point, leafy = leaf amount (vertex alpha),
// lift = plants test sun shadows from this far above their own crown, rigid = rocks (back faces flip the normal)
// Rock and cliff paint (2026-12-14, Grigor liked the softer cliffs of the cave test): the vertex colour reaches the
// shader already linear, so rocks skip the second pow (that made them dark brick red). Then the cave-test sandstone:
// warm salmon sandstone, cream strata lines that follow world height, pale bleached tops.
uniform vec3 rock_tint = vec3(1.0);
uniform vec3 plant_tint = vec3(1.0);   // the land's plant colour (planet chunks set it by region: salt pan paler, red canyon browner, cold desert greyer)
uniform float stone_mix = 0.0;  // loose stones (pebble and flat-stone clutter): how far their brown paint is pulled to the land's rock colour
uniform float rock_mix = 0.0;   // the land's rock colour (planet chunks set it by biome; 1 = Halden's salmon sandstone)

vec3 rock_paint(vec3 vc, vec3 n, vec3 wp) {
	vec3 a = mix(vec3(dot(vc, vec3(0.3, 0.55, 0.15))), vc, 0.7) * vec3(1.04, 1.0, 0.98);
	vec3 pale = vec3(0.8, 0.6, 0.42);
	float s = wp.y / 0.34 + (wx_noise(wp.xz * 0.11) - 0.5) * 3.2 + (wx_noise(wp.xz * 0.8 + wp.y * 0.7) - 0.5) * 0.7;
	float stripe = smoothstep(0.42, 0.78, abs(fract(s) - 0.5) * 2.0);
	float thick = smoothstep(0.35, 0.7, wx_noise(vec2(floor(s) * 0.37, 1.7)));
	a = mix(a, pale, stripe * mix(0.34, 0.66, thick));
	a = mix(a, pale * 1.04, smoothstep(0.55, 0.9, n.y) * 0.55);
	float lum = dot(a, vec3(0.3, 0.55, 0.15));
	return mix(a, vec3(lum) * rock_tint * 1.25, rock_mix);
}

// strata relief (terrain library): the cream strata lines are also thin ledges, so the sun catches the layers and cliff faces read as
// stacked rock, not a painted stripe. Same stripe function as rock_paint; metres of height, bent into the normal by derivatives.
float rock_relief(vec3 wp) {
	float s = wp.y / 0.34 + (wx_noise(wp.xz * 0.11) - 0.5) * 3.2 + (wx_noise(wp.xz * 0.8 + wp.y * 0.7) - 0.5) * 0.7;
	float ledge = smoothstep(0.42, 0.78, abs(fract(s) - 0.5) * 2.0);
	float thick = smoothstep(0.35, 0.7, wx_noise(vec2(floor(s) * 0.37, 1.7)));
	return ledge * mix(0.02, 0.05, thick) + 0.03 * (wx_noise(wp.xz * 1.7 + wp.y * 2.3) - 0.5);
}

vec3 kit_light(vec3 vc, vec3 n, vec3 wp, float leafy, float lift, bool rigid, bool front, vec2 frag, mat4 inv_view, float rock) {
	vec3 a = pow(vc, vec3(2.2));
	if (rock > 0.5) {
		a = rock_paint(vc, n, wp);
		float rh = rock_relief(wp);
		vec3 dpx = dFdx(wp) + n * dFdx(rh);
		vec3 dpy = dFdy(wp) + n * dFdy(rh);
		vec3 nb = normalize(cross(dpx, dpy));
		nb = dot(nb, n) < 0.0 ? -nb : nb;
		n = normalize(mix(n, nb, 0.6));
	} else {
		a *= plant_tint;
		if (stone_mix > 0.0) {
			a = mix(a, vec3(dot(a, vec3(0.3, 0.55, 0.15))) * rock_tint * 1.25, stone_mix);
		}
	}
#ifdef KIT_PLANT
	// paint, not photo: a little more colour than the raw palette
	a = clamp(mix(vec3(dot(a, vec3(0.3, 0.55, 0.15))), a, 1.3) * 1.2, 0.0, 1.0);
#endif
	// painted grain: broad soft blotches, no fine speckle
	float g = wx_noise(wp.xz * 2.1 + wp.y * 1.3) * 0.6 + wx_noise(wp.xz * 6.5 + wp.y * 3.7) * 0.4;
	a *= 0.93 + 0.14 * g;
	if (rigid && !front) {
		n = -n;
	}
	// rain: stone and wood darken, tops first
	float wet = wx_b.x * (0.55 + 0.45 * clamp(n.y, 0.0, 1.0));
	a *= 1.0 - wet_dark * wet;
	// a plant is a loose volume in the height buffer: testing from inside it would shade every leaf, so the test
	// starts above its own crown (other things still shade it) and the form comes from the foliage normals
	float vis = sun_visibility(wp + vec3(0.0, lift, 0.0), lift > 0.0 ? vec3(0.0, 1.0, 0.0) : n, frag);
	vec3 lit = paint_light(a, n, vis) + a * lamp_light(wp, n);
#ifdef KIT_PLANT
	// plants are drawn after the thin-line pass (leaf cards would turn into a scribble of lines), so they get
	// a painted edge instead: the clump darkens and warms where it turns away from the camera
	vec3 vdir = normalize((inv_view * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	float rim = 1.0 - smoothstep(-0.2, 0.35, dot(n, vdir));
	lit = mix(lit, lit * vec3(0.55, 0.45, 0.45), rim * 0.45);
	// sun coming through the leaves on the shadow side
	lit += a * sun_color.rgb * vis * 0.3 * leafy * (1.0 - smoothstep(-0.1, 0.4, dot(n, sun_dir)));
#endif
	return lit;
}
