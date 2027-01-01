// Lava (01-01, Grigor: "The lava should be glowing ... on the map, if I see yellow or red, it should be visually what I see as
// well"). Where it lies and how wide it is, the same sums as PlanetSights.lava (pixel/planet/sights.gd: change both), for the
// ground, the map and the air over it. At most LV_THIN half a width: a red stream; wider: the yellow kind nobody crosses.
// Included after land.gdshaderinc.
const float LV_CINDER = 0.45;
const float LV_THIN = 1.6;
const float LV_CRUST = 3.2;

// x metres in from its edge (under 0: how far off it is, -99 none near), y half its width, z metres off the line the thin
// streams run along, w 1 where that line is hot, 0 where it is cold crust (and bridges the rivers).
// cinder: land_feel's z, over: metres of lava over its bed, rv: the river here (pl_bare), pool: sg_ink
vec4 lv_at(vec2 xz, float cinder, float over, vec4 rv, vec4 pool) {
	vec4 o = vec4(-99.0, 0.0, 99.0, 0.0);
	if (pool.w > 0.5) {
		if (pool.z > 0.5 && pool.z < 1.5) {
			o.xy = vec2(pool.x, 9.0);
		}
		return o;
	}
	if (cinder <= LV_CINDER) {
		return o;
	}
	vec2 t = xz / 32.0 - 0.5;
	ivec2 p = ivec2(floor(t));
	t = fract(t);
	ivec2 b = PL_AT + ivec2(256, 768);
	vec2 c00 = texelFetch(hmap, b + (p & ivec2(255)), 0).rg;
	vec2 c10 = texelFetch(hmap, b + ((p + ivec2(1, 0)) & ivec2(255)), 0).rg;
	vec2 c01 = texelFetch(hmap, b + ((p + ivec2(0, 1)) & ivec2(255)), 0).rg;
	vec2 c11 = texelFetch(hmap, b + ((p + 1) & ivec2(255)), 0).rg;
	vec2 g = mix(mix(c00, c10, t.x), mix(c01, c11, t.x), t.y);
	vec2 rise = vec2(mix(c10.y - c00.y, c11.y - c01.y, t.y), mix(c01.y - c00.y, c11.y - c10.y, t.x)) / 32.0;
	vec2 wig = pl_grove(xz);
	float off = (g.y - 0.5) / max(length(rise), 0.004) + (wig.y - 0.5) * 5.0;
	float hw = 1.5 * smoothstep(0.52, 0.72, g.x) * smoothstep(0.5, 0.8, cinder) * (1.0 - pool.w) * mix(0.55, 1.05, wig.x);
	o.z = abs(off);
	o.w = step(0.15, hw);
	if (hw > 0.15) {
		o.xy = vec2(hw - abs(off), hw);
	}
	if (rv.y > 0.3) {
		float d = rv.y - abs(rv.x);
		if (d > 0.0) {
			d = over > 0.0 ? max(d, 0.05) : -0.5;
		}
		if (g.x < 0.48) {
			d = min(d, abs(off) - LV_CRUST);
		}
		if (d > o.x) {
			o.xy = vec2(d, rv.y);
		}
	}
	return o;
}
