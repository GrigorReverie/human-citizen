// What a tuft of the long grass needs to know about the planet's ground, worked out once for the land round the view
// (pixel/plants/grass.gd bakes it again every few metres he walks). Health round 2 (01-01, his phone read 14 pictures a
// second in the Grassland, 30 on the pad): every corner of every tuft worked the planet's land out for itself, about 90
// picture reads each, 65,000 times a picture. Now a tuft reads 8.
// Left half: height over `base` (rg, 256 m), metres of water (ba, -32 .. 32; under 0 dry, as pl_ground).
// Right half: the ground's own colour (rgb) and how tall and thick grass stands (a).
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://pixel/land.gdshaderinc"

uniform vec4 at;              // x, z of the corner, metres a cell, cells
uniform float base = 0.0;

vec2 two(float v) {           // 0..1 in two bytes
	v = clamp(v, 0.0, 1.0) * 65535.0;
	float hi = floor(v / 256.0);
	return vec2(hi, floor(v - hi * 256.0)) / 255.0;
}

void fragment() {
	vec2 c = floor(UV * vec2(at.w * 2.0, at.w));
	bool right = c.x >= at.w;
	c.x -= right ? at.w : 0.0;
	vec2 xz = at.xy + (c + 0.5) * at.z;
	vec4 pg = pl_ground(xz);
	if (right) {
		vec2 wob = pl_wob(xz);
		vec2 gro = pl_grove(xz);
		vec4 feel = land_feel_w(xz, wob);
		float m = land_long(feel.x, gro) * (feel.x > 0.0 ? step(land_snow_w(xz, wob), 0.15) : 0.0);      // (none stands up through snow)
		m *= step(land_mud(feel.y, pg.w, gro.y), 0.4);
		m *= 1.0 - smoothstep(0.50, 0.80, length(pg.yz));      // (nor on a wall of rock)
		COLOR = vec4(land_paint_w(xz, wob).rgb, m);
	} else {
		COLOR = vec4(two((pg.x - base) / 256.0), two((pg.w + 32.0) / 64.0));
	}
}
