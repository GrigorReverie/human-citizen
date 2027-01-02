#define SHADE_STILL            // (a bending crown keeps the light it has at rest, or its leaves would glitter)
#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/pixel_common.gdshaderinc"
#include "res://pixel/plants/plants.gdshaderinc"

float wall_occ(vec4 t, float h) {
	float e = 0.004;
	float a = 1.0 - smoothstep(-e, e, h - t.g);
	return t.a > t.b + 0.006 ? max(a, smoothstep(t.b - e, t.b + e, h) * (1.0 - smoothstep(t.a - e, t.a + e, h))) : a;
}

// the sun on a street wall: 1 in the light, 0 in shade. One look at the still picture (two while the sun moves on)
float px_wall_sun(vec3 p, float y0, vec2 frag) {
	vec2 muv = (p.xz - hf_mask_rect.xy) / hf_mask_rect.z;
	if (hf_mask_on.x < 0.5 || min(min(muv.x, muv.y), min(1.0 - muv.x, 1.0 - muv.y)) < 0.003) {
		return px_sun_np(p, vec3(0.0, 1.0, 0.0), frag);
	}
	float h = (p.y - y0) / 24.0;
	float occ = wall_occ(texture(hf_mask, mask_uv(muv)), h);
	if (hf_mask_on.z > 0.001) {
		occ = mix(occ, wall_occ(texture(hf_mask_prev, muv), h), hf_mask_on.z);
	}
	for (int i = 0; i < 4; i++) {
		occ = max(occ, pole_sun(p, pick4(i, pole0, pole1, pole2, pole3)));
	}
	return 1.0 - max(occ, ss_shadow(p, vec3(0.0, 1.0, 0.0)));
}

uniform sampler2D col : filter_linear_mipmap, repeat_disable;
uniform sampler2D nh : filter_linear_mipmap, repeat_disable;
uniform float lit = 1.0;
uniform float night = 0.0;
uniform float tree_true = 0.0;       // this atlas's trees take their light at their crown's true point (link tlight=0 = old)
uniform float lod_tree = 0.0;        // this atlas's tall swaying pictures (forest trees) give way to the canopy from the air
                                     // (2 = the planet's lands: stand apart enough to stay pictures up to a much wider view)
float tree_canopy() {
	return lod_tree > 1.5 ? smoothstep(300.0, 480.0, px_lod.y) : px_lod.x;
}

// a piece set down inside the walk-in cave (its rockfall): shown only while the cave's cutaway is in, lit like the cave
uniform float fade_k = 1.0;         // 12-24: how much of this picture shows, in an ordered dither (the Brask's landing swap)
uniform float snowy = 0.0;          // 1: a piece of the snow land: what comes back up off the snow is cool, and white edges do not burn out
uniform float gain = 1.0;           // 12-30: one picture's paint made lighter or darker (the Mule and the Outrider match)
uniform float mover = 0.0;          // 12-25: a moving sprite (rover, flying Brask): its light comes from a live march, never the still mask
uniform vec2 hull = vec2(0.0);      // a ship with parts laid on her: her own picture's anchor (0..1) and its top over the ground point (m)
uniform float true_depth = 1.0;    // 12-29 (TRUE_DEPTH shaders only): link tdepth=0 = the old one-depth pictures
uniform float room_half = 0.0;      // a ship's cutaway: how far from her middle line it is indoors (m); her engines and wings beyond it stand in the sun
uniform float storey_y = -1.0e5;    // a city house opened at one storey: its floor (world height); its own walls below that are outdoors
uniform vec4 house_box = vec4(0.0);  // ... and its walls (x0 z0 x1 z1)
uniform float relief = 0.0;         // walls full of sills, balconies and shutters: a narrow ledge takes the light of the wall it sits on
uniform float wall_y0 = 0.0;        // ... and reads the sun on it from the still picture (HeightField.walls), heights from here
// 12-31 (Grigor: "when I'm zoomed in, I should be able to see it in more details"): the same atlas drawn three times finer,
// laid out alike. fine_k 0 = the coarse picture, 1 = the fine one; it follows how big an art pixel is on the ground
uniform sampler2D fine : filter_linear, repeat_disable;
uniform float fine_k = 0.0;
// 12-31 the same for any place (ZoomDetail): its used pictures in one page, cut in tiles of 8 x 8 coarse dots (24 x 24 fine
// ones). Where a tile lies is written in the page itself, a flat 4 x 4 block a tile, four bits a channel (all full = nothing
// finer there): one more picture to read would be past the 16 a phone gives a drawing
uniform vec4 fine_box = vec4(0.0);     // the tiles of this atlas the map covers (x0 y0 x1 y1); 0 = laid out like the atlas (the city)
uniform vec2 fine_map = vec2(0.0);     // add to a tile: its block
vec4 fine_tex(vec2 uv, vec4 coarse) {
	if (fine_box.z < 0.5) {
		return texture(fine, uv);
	}
	vec2 p = uv * vec2(textureSize(col, 0)) / 8.0;
	vec2 t = floor(p);
	if (t.x < fine_box.x || t.y < fine_box.y || t.x >= fine_box.z || t.y >= fine_box.w) {
		return coarse;
	}
	vec4 m = floor(texelFetch(fine, ivec2(t + fine_map) * 4 + 1, 0) * 15.0 + 0.5);
	if (m.g > 14.0) {
		return coarse;
	}
	vec2 q = vec2(m.r + m.g * 16.0, m.b + m.a * 16.0) * 24.0 + clamp((p - t) * 24.0, 0.5, 23.5);
	return textureLod(fine, q / vec2(textureSize(fine, 0)), 0.0);
}
// 12-31 (Grigor: "When I go behind a building like this, the building should go away so I can see the alley and road"):
// the houses giving way now (SeePast): x, z of the piece, how far gone 0..1, the height it is cut down to (m)
uniform vec4 gone[6];
uniform vec4 gone_b[6];              // ... half its width and depth, and what leans on it is cut down to z metres with it, but for
uniform vec2 gone_him = vec2(0.0);   // what stands right beside him (x, z)
uniform float paving = 0.0;         // a whole street's ground in one picture: it lies on the land, not a step before it like a wall
uniform float own_room = 0.0;       // the parked ship's body, ramp and pods: all of them give way to her cutaway, however far out their cards stand
uniform vec4 car = vec4(0.0);        // a ship's cutaway: the rover in her hold (x, z, cos and sin of its heading; all 0 = none) ...
uniform float car_y = 0.0;           // ... and the floor it stands on: the plates under it are dark
uniform float inside = 0.0;         // (its own copy of the material: instance uniforms ran out of slots, 4096)
// 0 day .. 1 night: lit windows and door lamps (nh alpha below 1) glow
// walk-in buildings (phase 2 round 4): the building the captain is inside (outer walls, world x0 z0 x1 z1) and how far
// its cutaway picture has replaced it (x, 0..1). The swap is an ordered dither, so the pixel look holds.
#ifndef DEPTH_K
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define DEPTH_K 0.5
#else
#define DEPTH_K 1.0
#endif
#endif

// An iPhone takes at most 16 handed-on values in one program (the rover's had 17, so Godot refused it there and she was
// black blocks, 01-01): the small ones share one. app/check_shaders.py counts them before every app build.
varying vec4 small4;
#define psize small4.x        // the picture's larger side (m)
#define nflip small4.y        // a mirrored picture: its normals mirror too
#define edge_k small4.z       // 1 inside the height buffer's square, 0 at its edge (tree pictures hand over to the far canopy)
#define crushed small4.w      // 0..1 run over (darker, flattened)
#ifdef RIG
varying vec2 rig2;
#define rig_dh rig2.x
#define rig_y0 rig2.y
#endif
varying vec4 rect;
varying vec3 base;
varying vec4 axr4;
#define axr axr4.xyz
#define stiff step(0.5, axr4.w)      // 1 = a solid thing, 0 = a plant
#define leafy max(-axr4.w, 0.0)       // ... a tree's leaves: how hard the wind turns them
varying vec4 ones4;            // (Apple's limit is 60 numbers in all, the engine's own among them: single ones share a value)
#define hgt ones4.x
#define far_k ones4.y
#define local_x ones4.z
#define front ones4.w
varying flat vec4 look;       // what this one wears over its picture (PieceLooks): paint r g b, and rust (high four bits) with dust (low four)
varying vec3 qpos;
varying vec4 pairs4;
#define half_w pairs4.xy      // a building's own half width and depth (m)
#define gone_v pairs4.zw      // how far gone, down to what height
#ifdef RIG
// 12-30 the Outrider (pixel/rover/outrider_sprite.gd): one vehicle out of several pictures (body, six wheels, arms, ramp,
// turret), each its own instance. The instance's basis holds a flat 2 x 2 in the picture's plane (x, y of the first two
// columns) so a piece can lean, and how much higher that lean puts each corner (their z). COLOR.g = the height the
// baked height map starts at. Light and depth come from the vehicle's own spot, the same for every piece.
uniform vec3 rig_at = vec3(0.0);
uniform float in_room = 0.0;          // 1 on a ship's ramp .. 2 in her hold: stands in a ship: part of her cutaway, lit like it, not something in front of it
uniform float lamp_k = 1.0;           // her lamps: 1 on, 0 off
// her paint (OutriderSprite.PAINTS): the baked white panels and orange details take these; glass, metal, rubber and lamps
// keep their own colours. paint_on 0 = factory, the pictures as they are
uniform float paint_on = 0.0;
uniform vec3 paint_main = vec3(1.0);
uniform vec3 paint_acc = vec3(1.0);
// 01-02 in water (WaterRide, pixel/library/abilities/water_ride.gd): the surface's height, 1 while she is in it, how white it
// froths along her, how long a skirt of her shows through below it (m). What lies deeper is the water's
uniform vec4 rig_water = vec4(0.0);
uniform vec2 rig_wet = vec2(0.0);      // still wet up to this height (world), how wet 0..1
float rig_line(vec3 at_p) {             // the water's edge on her: it laps, in steps, never one straight cut
	float lap = px_noise(vec2(dot(at_p.xz, vec2(1.7, -1.7)), floor(TIME * 5.0) * 0.37)) - 0.5;
	return rig_water.x + lap * (0.07 + 0.14 * rig_water.z);
}
vec3 rig_paint(vec3 c) {
	float mx = max(c.r, max(c.g, c.b));
	float sat = (mx - min(c.r, min(c.g, c.b))) / max(mx, 0.004);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float k = clamp((l - 0.463) / 0.176, 0.0, 1.0) * clamp((0.24 - sat) / 0.08, 0.0, 1.0);
	k *= (c.r >= c.b - 0.024 || sat < 0.09) ? 1.0 : 0.0;
	vec3 o = mix(c, min(l * 1.08 * paint_main, vec3(1.0)), k);
	return c.r > c.b * 1.8 && c.r > 0.431 && c.g < c.r * 0.78 ? mx * paint_acc : o;
}
#ifdef KIT
// 01-02 a vehicle put together from parts (library/vehicle_sprite.gd): the picture holds where paint goes, not which. Its alpha says
// which of the three paints a dot takes (255 none, 224, 192, 160), its red how light it is there. Rust, faded paint, dents and dirt
// are laid over it by where they are on her, the same from every side.
uniform vec3 kit_paint[3];
uniform vec4 kit_wear = vec4(0.0);      // rust 0..1, dirt 0..1, her own pattern, brake lights
uniform vec3 kit_dirt = vec3(0.78, 0.58, 0.36);
uniform vec4 kit_dent[6];               // where on her (along, up, to her right) and how deep 0..1
uniform vec2 kit_head = vec2(1.0, 0.0); // cos, sin of her heading
uniform vec3 kit_at = vec3(0.0);        // where she stands (rig_at lies on the water's top while she floats)
uniform float kit_wheel = 0.0;          // 1 = this sheet is wheels
float kit_n3(vec3 a) {
	return px_noise(a.xy + a.z * 1.7) * 0.5 + px_noise(a.zy * 1.1 + a.x * 1.3 + 11.0) * 0.5;
}
// pc the picture's colour, cls its paint (0 none), a the spot on her (m), facing = how much it looks up
vec3 kit_look(vec3 pc, int cls, vec3 a, float facing) {
	vec3 q5 = (floor(a / 0.05) + 0.5) * 0.05;
	vec3 sd = q5 + kit_wear.z;
	if (cls > 0) {
		pc = kit_paint[cls - 1] * pc.r / 0.8;
	}
	float lum = dot(pc, vec3(0.3, 0.59, 0.11));
	if (cls > 0) {
		float fad = smoothstep(0.45, 0.75, kit_n3(sd * 0.9));
		pc = mix(pc, mix(vec3(lum), pc, 0.6) * 1.1 + 0.03, fad * kit_wear.x * 0.7);
		float foot = 1.0 - smoothstep(0.25, 0.85, a.y);
		float rn = kit_n3(sd * 3.3) * 0.62 + kit_n3(sd * 9.0) * 0.38 + foot * 0.16 + facing * 0.03;
		float from = mix(0.98, 0.50, kit_wear.x);
		vec3 rc = mix(vec3(0.34, 0.19, 0.11), vec3(0.58, 0.32, 0.17), kit_n3(sd * 7.0)) * (0.55 + 0.7 * lum);
		pc = mix(pc, pc * 0.62, smoothstep(from - 0.05, from, rn) * 0.5);
		pc = mix(pc, rc, smoothstep(from, from + 0.05, rn) * 0.92);
		for (int di = 0; di < 6; di++) {
			float dw = kit_dent[di].w;
			if (dw <= 0.0) {
				continue;
			}
			float dk = 1.0 - smoothstep(0.0, 0.25 + 0.55 * dw, length((q5 - kit_dent[di].xyz) * vec3(1.0, 1.3, 1.0)));
			if (dk <= 0.0) {
				continue;
			}
			float cre = abs(px_noise(sd.xy * 6.0 + sd.zz * 3.0) - 0.5) * 2.0;
			pc *= 1.0 - 0.28 * dk - 0.42 * dk * (1.0 - smoothstep(0.0, 0.4, cre));
			float scr = step(0.76 - 0.34 * dk * dw, px_noise(vec2(sd.y * 16.0, (sd.x + sd.z) * 2.2)));
			pc = mix(pc, vec3(0.52, 0.53, 0.53) * (0.6 + 0.6 * lum), scr * dk * 0.75);
		}
	}
	float cov = (1.0 - smoothstep(0.12, 0.18 + 1.25 * kit_wear.y, a.y + (kit_n3(sd * 2.6) - 0.5) * 0.55)) * min(1.0, kit_wear.y * 2.0) * 0.85 + smoothstep(0.55, 0.95, facing) * smoothstep(0.45, 0.75, kit_n3(sd * 2.2)) * kit_wear.y * 0.55;
	return mix(pc, kit_dirt * (0.72 + 0.45 * lum), clamp(cov, 0.0, 0.9));
}
#endif
#endif

// a colour over what is bare on a picture: greys and dull metal take it, keeping their own light and dark; what has a colour of
// its own (rust, lettering, timber, rails, glass) stays. h = height above the ground: the plinth is never painted
vec3 px_paint(vec3 c, vec3 paint, float h) {
	float mx = max(c.r, max(c.g, c.b));
	float sat = (mx - min(c.r, min(c.g, c.b))) / max(mx, 0.004);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float k = (1.0 - smoothstep(0.26, 0.38, sat)) * smoothstep(0.30, 0.42, h) * (1.0 - smoothstep(0.76, 0.84, l));
	return mix(c, min(paint * (0.36 + min(l, 0.62) * 1.10), vec3(1.0)), k * 0.94);
}

// a rock of another stone (PieceLooks.STONES): its light and dark, beds and cracks stay, and a breath of its own colour
vec3 px_stone(vec3 c, vec3 stone) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	return clamp(mix(stone * (0.10 + l * 2.05), c, 0.10), vec3(0.0), vec3(1.0));
}

// what lies on top of a rock (PieceLooks.COVERS, 1..5 moss, 6..10 snow, 11..15 sand): thick on the flats, thin down the sides, torn at its edge
vec3 px_cover(vec3 c, float code, float up, float x, float h, vec2 at, vec2 top_at) {
	float kind = floor((code - 1.0) / 5.0);
	float k = (code - kind * 5.0) / 5.0;
	vec2 s = fract(at * 0.137) * 40.0;
	float ragged = px_noise(vec2(x * 0.7, h * 0.9) + s) * 0.72 + px_noise(vec2(x, h) * 3.1 + s.yx) * 0.28;
	vec2 g = up > 0.6 ? fract(top_at * 0.01) * 100.0 : vec2(x, h);      // (flat tops have no height to draw by)
	float grain = px_noise(g * 2.6 + s) * 0.45 + px_noise(g * 6.0 + s.yx) * 0.55;      // (its own grain: cushions, drifts)
	float over = up + (ragged - 0.5) * 0.7 - (1.05 - 0.75 * k);
	float on = smoothstep(0.0, 0.22, over + (grain - 0.5) * 0.16);
	float deep = smoothstep(0.02, 0.40, over);                  // thin and dark at the rim, full where it lies deep
	vec3 to = kind < 0.5 ? mix(vec3(0.15, 0.19, 0.10), mix(vec3(0.24, 0.31, 0.13), vec3(0.37, 0.41, 0.18), ragged), deep) * (0.72 + 0.56 * grain) : kind < 1.5 ? vec3(0.86, 0.90, 0.96) * (0.95 + 0.08 * grain) : mix(vec3(0.70, 0.55, 0.36), vec3(0.80, 0.66, 0.45), ragged) * (0.93 + 0.12 * grain);
	return mix(c, to * (0.80 + 0.45 * dot(c, vec3(0.3, 0.59, 0.11))), on * 0.94);
}

// what sun, sand and damp do to it: paint gone pale in patches, rust that starts somewhere and runs straight down, sand blown
// against the foot and lying on top. All from where it stands, so no two are alike
vec3 px_wear(vec3 c, vec3 n, float h, float x, vec2 at, vec2 top_at, float rust, float dust) {
	float side = 1.0 - smoothstep(0.30, 0.65, n.y);
	vec2 s = fract(at * 0.137) * 40.0;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float pale = smoothstep(0.42, 0.75, px_noise(vec2(x * 0.55, h * 0.5) + s));
	c = mix(c, mix(vec3(l), c, 0.62) * 1.13 + 0.025, pale * 0.55 * max(rust, dust) * step(0.3, h));
	float from = px_noise(vec2(x * 0.9, floor(h / 1.1) * 3.7) + s.yx);               // which seams weep
	float run = px_noise(vec2(x * 6.5, h * 0.35) + s);
	float len = fract(h / 1.1);
	float r = smoothstep(0.50, 0.66, from) * smoothstep(0.52, 0.74, run) * smoothstep(0.05, 0.9, len + 0.25 * run) * side;
	r = max(r, smoothstep(0.72, 0.80, px_noise(vec2(x, h) * 3.1 + s)) * smoothstep(0.5, 0.7, from) * side);           // and where it has come off
	c = mix(c, vec3(0.43, 0.25, 0.15) * (0.55 + 0.9 * l), clamp(r * rust * 1.35, 0.0, 0.86));
	float foot = 1.0 - smoothstep(0.0, 0.25 + 0.75 * px_noise(vec2(x * 1.1, 3.0) + s), h);
	float lies = smoothstep(0.70, 0.92, n.y) * smoothstep(0.44, 0.68, px_noise(top_at * 1.1) * 0.7 + px_noise(top_at * 3.7) * 0.3);
	return mix(c, vec3(0.76, 0.56, 0.37) * (0.72 + 0.5 * l), clamp((foot * side * 0.75 + lies * 0.70) * dust, 0.0, 0.85));
}

void vertex() {
	rect = INSTANCE_CUSTOM;
	base = MODEL_MATRIX[3].xyz;
	gone_v = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		if (gone[i].z > 0.0 && abs(gone[i].x - base.x) + abs(gone[i].y - base.z) < 0.6) {
			gone_v = gone[i].zw;
		} else if (gone[i].z > 0.0 && gone_b[i].z > 0.0 && gone_v.x == 0.0 && max(abs(gone[i].x - base.x) - gone_b[i].x, abs(gone[i].y - base.z) - gone_b[i].y) < 0.55) {
			gone_v = vec2(gone[i].z * smoothstep(4.0, 5.5, distance(base.xz, gone_him)), gone_b[i].z);
		}
	}
	float w = length(MODEL_MATRIX[0].xyz);
	float hp = length(MODEL_MATRIX[1].xyz);
	psize = max(hp, length(MODEL_MATRIX[0].xyz));
#ifndef RIG
	look = vec4(MODEL_MATRIX[0].yz, MODEL_MATRIX[1].xz) * 100.0;
#else
	look = vec4(0.0);
	w = length(MODEL_MATRIX[0].xy);
	hp = length(MODEL_MATRIX[1].xy);
	psize = 8.0;
#endif
	float flip = sign(dot(MODEL_MATRIX[2].xyz, vec3(1.0)) + 0.0001);
	nflip = flip;
#ifdef KIT
	nflip = flip * (1.0 + COLOR.r * 10.0);          // (how far a piece steps before the others, m: lamps and racks before the body they sit on, wheels behind it)
#endif
	front = length(MODEL_MATRIX[2].xyz) - 1.0;
	axr4.w = 1.0 - step(0.01, COLOR.r);
	half_w = front * 2.0 * vec2(COLOR.g, 1.0 - COLOR.g);
	// (below 0: a plant from the prop kits, lit like the solid props it was rendered with, but it gives way like a bush)
	float sway = abs(COLOR.r);
	float anchor = COLOR.b;
	hgt = COLOR.a * 64.0;
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 U = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 B = normalize(INV_VIEW_MATRIX[2].xyz);
	axr = normalize(vec3(R.x, 0.0, R.z));
	// VERTEX: unit quad x -0.5..0.5, y 0..1 (bottom of the picture = 0)
	float vy = VERTEX.y - anchor;          // picture units above the anchor
	float up = max(vy, 0.0);
	float t = tree_wind.w;
	// only swaying things (grass, brush) bend away from people and the ship's downwash. Grigor 12-21 (recordings at
	// Widow's Gate and in the cantina): stiff pictures bent too, so a whole building sheared while he walked by
	// Grigor 12-22: "when I walk and bump against tall trees, they move" - only plants up to about head height give
	// way to people, the rover and the downwash; trees just sway in the wind
	// 12-30 ("The bushes and stuff don't move much when I walk through"): they lean right out of the way of whoever walks
	// by (plants.gdshaderinc), swing back, and bow to the gusts. Tall trees keep their slow sway
	float ph = hp * (1.0 - anchor);            // the plant's own height in the picture (m)
	float small = sway > 0.01 ? 1.0 - smoothstep(2.4, 3.8, COLOR.r < 0.0 ? ph : hgt) : 0.0;
	// 01-01 ("I don't see the trees bending"): a tree bends from its foot up, as far as its shade does on the ground
	float tall = COLOR.r > 0.01 ? 1.0 - small : 0.0;
	// run over (trail map): a swaying plant lies down flat and leans away, then stands back up over a minute or so
	// (a woody bush springs up behind a walker; soft grass keeps the path he trod)
	float tr = sway > 0.01 ? trail_trample(base.xz) * small : 0.0;
	tr *= mix(smoothstep(0.4, 0.9, tr), 1.0, smoothstep(0.6, 0.9, sway));
	crushed = tr;
	vy *= 1.0 - 0.72 * tr;
	vec3 wv = base + R * (VERTEX.x * w * (1.0 + 0.35 * tr)) + U * (vy * hp);
	if (tall > 0.0 && tree_wind.z > 0.0) {
		float high = clamp(up / max(1.0 - anchor, 0.01), 0.0, 1.0) * hgt;
		vec2 bend = tree_sway(base.xz, high) * tall;
		wv += vec3(bend.x, 0.0, bend.y);
		axr4.w = -tall * tree_wind.z * (0.25 + 0.75 * wind_gust(base.xz, t, tree_wind.xy)) * (1.0 - smoothstep(0.045, 0.085, px_lod.z));
	}
	if (small > 0.0) {
		vec3 push = plant_push(base.xz);
		if (w > 1.2) {
			// a wide bush answers on the side he brushes, not only when he walks through its middle
			vec3 side = plant_push(base.xz + axr.xz * (VERTEX.x * w * 0.64));
			push += side * 0.7 * clamp(w - 1.2, 0.0, 1.0);
		}
		vec2 lean = push.xy * mix(0.75, 1.1, sway) + plant_wind(base.xz, t, COLOR.g, wind, smoothstep(0.03, 0.07, px_lod.z)) * sway * 0.9;
		lean += vec2(sin(t * 23.0 + COLOR.g * 40.0), cos(t * 19.0 + COLOR.g * 70.0)) * push.z * 0.12;      // leaves shaken
		vec2 wash = push_bend(base.xz) * sway;                                    // the ship's downwash, whipping
		lean += wash * (0.85 + 0.3 * sin(t * 17.0 + base.x * 1.7 + COLOR.g * 6.0));
		wv += plant_move(lean * small * (1.0 - 0.6 * tr), clamp(up / max(1.0 - anchor, 0.01), 0.0, 1.0), ph);
	}
	// below the anchor (front pebbles, roots) the picture comes towards the camera so the ground never cuts it
	// (spread evenly from the picture's foot to its top, as its four corners always did: the card has more rows now)
	float pull = anchor * (1.0 - VERTEX.y) * (1.0 - 0.72 * tr) * hp;
	if (COLOR.g > 1.5) {
		// a part laid on a ship's picture (PixelPieces.add): it has its own, smaller rectangle, so the line above put one
		// that lies wholly below the ship's ground point (the Brask's ramp, her near stern pod) under the ground (12-31)
		pull = COLOR.g > 2.5 ? (anchor - VERTEX.y) * hp + 0.2 : hull.x * (hull.y - vy * hp) + 0.2;
	}
	wv += B * (pull * 1.43 + 0.25);
#ifdef RIG
	{
		float ry = VERTEX.y - anchor;
		wv = base + R * (VERTEX.x * MODEL_MATRIX[0].x + ry * MODEL_MATRIX[1].x) + U * (VERTEX.x * MODEL_MATRIX[0].y + ry * MODEL_MATRIX[1].y) + B * 0.25;
		rig_dh = VERTEX.x * MODEL_MATRIX[0].z + ry * MODEL_MATRIX[1].z;
		rig_y0 = COLOR.g;
	}
#endif
	local_x = VERTEX.x * w;
	edge_k = 1.0;
	if (lod_tree > 0.5 && px_lod.w > 0.0 && hgt > 4.0) {
		// past the dressed ground (px_lod.w m round the focus) the far canopy stands in for the forest: a tree gives way
		// to it over the outer quarter, so trees never pop in as their ground is dressed, nor end along a hard line
		float dd0 = distance(base.xz, px_focus.xz);
		edge_k = 1.0 - smoothstep(0.86 * px_lod.w, 0.97 * px_lod.w, dd0);
	}
	if (lod_tree > 0.5 && (tree_canopy() > 0.995 || edge_k < 0.01) && sway > 0.01 && hgt > 4.0) {
		wv = vec3(0.0, -1.0e5, 0.0);          // all canopy: the tree is not drawn at all (no pixels to light)
	}
#ifdef GHOST
	wv += B * ghost_push;          // the ghost card stands in front of the picture's own pixels (it never ghosts itself)
#endif
	qpos = wv;
	vec4 vp = VIEW_MATRIX * vec4(wv, 1.0);
	far_k = clamp((-vp.z - 40.0) / 900.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vp;
	UV = vec2(flip < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
}

void fragment() {
	vec2 uv = rect.xy + UV * rect.zw;
	if (axr4.w < -0.02 && UV.y < 0.72) {
		// leaves stir in the wind: the crown's picture ripples by about 0.1 m, more in a gust (smoothly, or close by it would tear)
		vec2 dot_n = vec2(textureSize(col, 0));
		float a_m = max(rect.z * dot_n.x, rect.w * dot_n.y) / max(psize, 0.1);       // dots of the picture in a metre
		vec2 at_dot = uv * dot_n / a_m * 10.0;
		float beat = tree_wind.w * 2.2 + base.x;
		vec2 stir = vec2(sin(at_dot.x * 0.55 + at_dot.y * 0.34 + beat) + 0.5 * sin(at_dot.y * 0.91 - beat * 1.7), sin(at_dot.y * 0.62 - at_dot.x * 0.27 - beat * 1.2));
		uv = clamp(uv + stir * 0.11 * a_m * min(leafy, 1.0) / dot_n, rect.xy, rect.xy + rect.zw);
	}
	vec4 c = texture(col, uv);
	if (fine_k > 0.0) {
		if (px_rich.x > 0.5 && px_lod.z > 0.03) {
			// an art pixel covers two or three of the fine dots: take the middle of four, or they sparkle
			vec2 fo = vec2(px_lod.z * 0.25 / (0.06 * 1.0)) / vec2(textureSize(col, 0));
			c = mix(c, 0.25 * (fine_tex(uv + fo, c) + fine_tex(uv - fo, c) + fine_tex(uv + vec2(fo.x, -fo.y), c) + fine_tex(uv + vec2(-fo.x, fo.y), c)), fine_k);
		} else {
			c = mix(c, fine_tex(uv, c), fine_k);
		}
	}
	if (c.a < 0.5) {
		discard;
	}
	float bayer = px_bayer(FRAGCOORD.xy) + 0.03;
	if (px_lod.z > 0.0 && psize < px_lod.z * 3.0) {
		discard;                              // about three art pixels or less (most of a picture is clear round it): it would only blink as the view moves
	}
	if (fade_k < 0.999 && bayer >= fade_k) {
		discard;                              // dithered in or out (the Brask's flying picture hands over to the landed one)
	}
	if (lod_tree > 0.5 && stiff < 0.5 && hgt > 4.0 && (bayer < tree_canopy() || bayer >= edge_k)) {
		discard;                              // crossing over to the canopy (by the view's width, or at the buffer's edge)
	}
#ifdef RIG
	{
		// each pixel sorts by the ground under it (as TRUE_DEPTH does for buildings), measured from the ground she stands on
		vec3 fr = -normalize(INV_VIEW_MATRIX[2].xyz);
		vec3 gr = qpos + fr * ((base.y + rig_y0 + rig_dh + texture(nh, uv).b * hgt - qpos.y) / fr.y);
		gr.y = rig_at.y;
#ifdef GHOST
		gr -= fr * 1.9;                 // (nearer than her own picture: she never ghosts herself)
#else
		gr -= fr * 0.7;
#endif
#ifdef KIT
		gr -= fr * (abs(nflip) - 1.0);
#endif
		float dz = dot(vec3(VIEW_MATRIX[0][2], VIEW_MATRIX[1][2], VIEW_MATRIX[2][2]), gr - qpos) * PROJECTION_MATRIX[2][2];      // (the camera is orthographic)
		// (in steps of 1/65536: the depth pass and the colour pass are compiled apart and round the last bit differently, and
		// where they disagreed the pixel stayed empty: specks of the bare background on her as she climbed a ship's ramp)
		DEPTH = clamp(round((FRAGCOORD.z + dz * DEPTH_K) * 65536.0) / 65536.0, 0.0, 1.0);
	}
	float rig_h = base.y + rig_y0 + rig_dh + texture(nh, uv).b * hgt;      // this pixel's height in the world
	if (front > 0.004 && rig_h - base.y < front + 0.05 * (px_noise(qpos.xz * 9.0) - 0.5)) {
		discard;          // a wheel that has sunk in: the ground hides its foot (`front` is free here: how deep, OutriderSprite._cut)
	}
	float rig_over = rig_water.y > 0.5 ? rig_h - rig_line(qpos) : 9.0;      // ... and over the water
	if (rig_over < -rig_water.w) {
		discard;
	}
#endif
#ifdef GHOST
	ALBEDO = ghost_col.rgb;
	ALPHA = ghost_a;
#else
#ifdef CUT
	if (bayer >= wi_t.x) {
		discard;
	}
#else
	if (inside > 0.5) {
		if (bayer >= wi_t.y) {
			discard;
		}
#ifdef RIG
	} else if (in_room > 0.5) {
		// (12-31, Grigor: "I don't see the rover inside the brask . It should be visible": she gave way to the very room she
		// stood in, like a crate in front of a house)
#endif
	} else if (wi_t.x > 0.0 && bayer < wi_t.x && (own_room > 0.5 || base.x > wi_box.x && base.x < wi_box.z && base.z > wi_box.y && base.z < wi_box.w)) {
		discard;
	}
#endif
	// (Grigor 12-20: no see-through hole round the captain any more; a ghost of him shows through instead, see
	// shaders/sprite_ghost.gdshader. The hole also sat beside him: VERTEX here is not the drawn point.)
	vec4 t = texture(nh, uv);
	if (gone_v.x > 0.0 && bayer < gone_v.x && t.b * hgt >= gone_v.y) {
		discard;
	}
#ifdef PLAIN                            // (pixel/app_start.gd: the picture as it is, no light)
	ALBEDO = c.rgb * 0.8;
#else
	vec2 nxy = t.xy * 2.0 - 1.0;
	nxy.x *= sign(nflip + 0.0001);
	float nz = sqrt(max(0.0, 1.0 - dot(nxy, nxy)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nxy, nz, 0.0)).xyz);
	// swaying plants are thin blades whose baked normals point every way, many straight down at the roots: lit by
	// them, the lower half of every grass tuft went black (Grigor 12-22 NOTE in the clearing). Foliage takes a soft
	// normal: mostly up and towards the camera, a little of its own for texture
	if (stiff < 0.5) {
		vec3 tcam = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
		n = normalize(mix(n, normalize(vec3(0.0, 1.0, 0.0) + tcam * 0.45), 0.7));
	}
	if (px_rich.x > 0.5 && fine_k > 0.0 && stiff > 0.5) {
		// what the fine picture shows is there in the light too: rivets, ribs and joints catch the sun on one side
		vec2 e = vec2(0.5) / vec2(textureSize(col, 0));
		vec3 lw = vec3(0.3, 0.59, 0.11);
		float l0 = dot(c.rgb, lw);
		float lx = dot(fine_tex(uv + vec2(e.x, 0.0), c).rgb, lw) - l0;
		float ly = dot(fine_tex(uv + vec2(0.0, e.y), c).rgb, lw) - l0;
		n = normalize(n + (-normalize(INV_VIEW_MATRIX[0].xyz) * lx * nflip + normalize(INV_VIEW_MATRIX[1].xyz) * ly) * 1.9 * fine_k);
	}
	n = normalize(n + vec3(0.0, 0.55 * snowy, 0.0));      // (snow light comes from everywhere: its sides are blue, not brown)
	vec3 wp = base + axr * local_x + vec3(0.0, t.b * hgt + 0.15, 0.0);
	// shadow audit 12-22: low town props (solar panels, stall awnings, sheds) stood their light point out in front of
	// themselves on the ground, where the neighbours' and their own shadows now fall: dark blocks on them. Only
	// buildings taller than 4 m do that now; low props take their true point (below)
	bool stand_out = front > 0.01 && hgt > 4.0;
	// the pixel's true point (orthographic view ray to its baked height): where a person's shadow lands on a wall
	vec3 fwd_t = -normalize(INV_VIEW_MATRIX[2].xyz);
	// (the baked height is a little noisy pixel to pixel: its neighbours that agree with it smooth it, so the shadow's
	// edge on a wall stays clean instead of speckled)
	vec2 nts = 1.0 / vec2(textureSize(nh, 0));
	float hb = t.b;
	float hs = t.b;
	float hn = 1.0;
	vec2 nsum = t.xy;
	// (12-29 speed: only the pictures that use the true point below read the eight neighbours)
	bool need_true = stand_out || (tree_true > 0.5 && stiff < 0.5 && hgt > 4.0);
	for (int k = 0; need_true && k < 8; k++) {
		float r = k < 4 ? 1.0 : 2.0;
		int kk = k % 4;
		vec2 o = vec2(kk == 0 ? r : (kk == 1 ? -r : 0.0), kk == 2 ? r : (kk == 3 ? -r : 0.0)) * nts;
		if (stiff < 0.5) {
			// a tall trunk: a step of the baked height is a row of its picture, so the rows over and under it count, not those
			// beside it (the edge of the shade on it came out as a comb)
			o = vec2(kk < 2 ? 1.0 : -1.0, kk % 2 == 0 ? r : -r) * nts;
		}
		vec3 nb = texture(nh, uv + o).xyz;
		float b2 = nb.z;
		nsum += nb.xy;
		if (abs(b2 - hb) < 0.04) {
			hs += b2;
			hn += 1.0;
		}
	}
	hb = hs / hn;
	vec3 wp_true = qpos + fwd_t * ((base.y + hb * hgt - qpos.y) / fwd_t.y);
	if (stand_out) {
		// a building: its visible walls and roof edge stand out towards the camera (ground direction of the view)
		vec3 tc = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
		wp += tc * (front * (1.0 - smoothstep(0.0, 1.0, abs(local_x) / max(front * 1.6, 0.1)) * 0.5) + 0.6);
	}
#ifndef CUT
	else if (tree_true > 0.5 && stiff < 0.5 && hgt > 4.0) {
		// Grigor 12-24 forest ("hard to tell apart", "white lines going up and down"): a tree lit at its picture's plane
		// shared one point per screen column, half of them inside its own crown in the shadow buffer: the crown came
		// out in lit and dark vertical stripes. Its pixels take their true point on the crown's surface (view ray to
		// the baked height), stepped out along the surface so the crown's own cell doesn't shade it: the side facing
		// the sun is lit, the far side in its own shade, one big shape each
		wp = wp_true + n * 0.8 + vec3(0.0, 0.1, 0.0);
		vec2 bent = tree_sway(base.xz, hb * hgt);              // (bent over by the wind: its light is read where it stands at rest)
		wp.xz -= bent;
	}
	else if (stiff > 0.5 && hgt > 0.5) {
		// shadow audit 12-22: once low props cast shadows again (height range fix), small solid pictures (solar
		// panels, stall awnings, the shed) lit at their plane shaded whole screen columns with their own shadow.
		// They take their true point too.
		// a big solid picture (the parked Brask, rocks, the arch): its pixels lie far in front of and behind the
		// picture's plane. Lit at the plane, a whole screen column shared one point, so shadows ran down the hull in
		// straight light and dark bands (Grigor 12-21 recording: "white shadows on the ship"). The camera is
		// orthographic: the pixel's true point is where its view ray reaches its baked height.
		vec3 fwd0 = -normalize(INV_VIEW_MATRIX[2].xyz);
		float hy0 = base.y + t.b * hgt;
#ifdef RIG
		hy0 += rig_y0 + rig_dh;
#endif
		wp = qpos + fwd0 * ((hy0 - qpos.y) / fwd0.y) + vec3(0.0, 0.15, 0.0);
	}
#endif
#ifdef CUT
	// a cutaway room: every pixel knows its height, and the camera is orthographic, so the pixel's true point is where
	// its view ray reaches that height. Its depth goes to the depth buffer: people walk between the tables, behind
	// the bar and the low front walls, and the lamps light the floor where it really is.
	vec3 ro = qpos;
	vec3 fwd = -normalize(INV_VIEW_MATRIX[2].xyz);
	float hy = base.y + t.b * hgt;
	vec3 tp = ro + fwd * ((hy - ro.y) / fwd.y);
	// moved from the picture's own depth by the true point's offset in clip space (so the depth range and direction
	// of the renderer stay its own business)
	vec4 cl = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(tp, 1.0));
	vec4 cq = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(qpos, 1.0));
	DEPTH = clamp(FRAGCOORD.z + (cl.z / cl.w - cq.z / cq.w) * DEPTH_K, 0.0, 1.0);
	wp = tp + vec3(0.0, 0.08, 0.0);
#endif
#ifdef TRUE_DEPTH
	// Grigor 12-29 still ("the doorway overlapping one of the characters"): a building picture took ONE depth, its
	// quad's, and the quad's below-the-anchor pull (made for front pebbles) is spread by its 4 corners over the whole
	// picture, so a tall building stood metres in front of itself and its step and wall covered people in front of
	// them. Each pixel now takes the depth of the ground right under its true point (view ray to its baked height):
	// the building sorts like a row of standing columns, the same way people sort by their feet (sprite push 0.7).
	if (stiff > 0.5 && true_depth > 0.5) {
		vec3 fwd_d = -normalize(INV_VIEW_MATRIX[2].xyz);
		float hy_d = base.y + t.b * hgt;
		vec3 g = qpos + fwd_d * ((hy_d - qpos.y) / fwd_d.y);
		g.y = base.y;
		g -= fwd_d * (paving > 0.5 ? 0.25 - 11.0 * smoothstep(0.3, 0.9, wi_t.w) : 0.7);                  // towards the camera like a person's feet, so the ground never cuts it
		vec4 cl_d = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(g, 1.0));
		vec4 cq_d = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(qpos, 1.0));
		DEPTH = clamp(FRAGCOORD.z + (cl_d.z / cl_d.w - cq_d.z / cq_d.w) * DEPTH_K, 0.0, 1.0);
	} else {
		DEPTH = FRAGCOORD.z;
	}
#endif
#ifdef RIG
#ifdef KIT
	{
		vec3 kd = wp - vec3(0.0, 0.15, 0.0) - kit_at;
		vec3 ka = vec3(kd.x * kit_head.x - kd.z * kit_head.y, kd.y, kd.x * kit_head.y + kd.z * kit_head.x);
		int cls = int((1.0 - texelFetch(col, ivec2(uv * vec2(textureSize(col, 0))), 0).a) * 255.0 / 32.0 + 0.5);
		c.rgb = kit_look(c.rgb, cls, kit_wheel > 0.5 ? ka * 3.0 : ka, n.y);
		if (kit_wheel > 0.5) {
			c.rgb = mix(c.rgb, kit_dirt * 0.8, min(0.55, kit_wear.y * 0.6) * step(0.4, px_noise(uv * 190.0)));
		}
		c.a = 1.0;
	}
#endif
	if (paint_on > 0.0 && rig_y0 != 0.0) {          // (the wheels stand on 0: their rims stay bare)
		c.rgb = mix(c.rgb, rig_paint(c.rgb), paint_on);
	}
	// wet: darker up to where the water stood, running off in streaks
	float rig_w = rig_wet.y * (1.0 - smoothstep(-0.05, 0.12, rig_h - rig_wet.x + 0.25 * (px_noise(vec2(local_x * 5.0, rig_h * 0.8)) - 0.5)));
	c.rgb *= mix(vec3(1.0), vec3(0.58, 0.61, 0.66), rig_w * step(1.0 - rig_wet.y, 0.25 + 0.75 * px_noise(vec2(local_x * 3.1, rig_h * 2.3) + 7.0)));
	if (rig_over < 0.0) {
		c.rgb *= vec3(0.30, 0.44, 0.47);          // what shows of her under the surface
	}
#endif
#if !defined(RIG) && !defined(CUT)
	if (look.r + look.g + look.b < -0.01 || (look.r + look.g + look.b < 0.004 && look.a > 1.5)) {
		float wr = floor(mod(look.a, 2.0) * 255.0 + 0.5);
		float lh = t.b * hgt;
		c.rgb = look.r + look.g + look.b < -0.01 ? px_stone(c.rgb, -look.rgb) : c.rgb;
		if (wr > 15.5) {
			c.rgb = px_cover(c.rgb, floor(wr / 16.0), n.y, local_x, lh, base.xz, wp_true.xz);
		}
		c.rgb = px_wear(c.rgb, n, lh, local_x, base.xz, wp_true.xz, 0.0, mod(wr, 16.0) / 15.0);
	} else if (look.r + look.g + look.b + look.a > 0.004) {
		float glows = step(0.97, t.a);                       // (a lit window is glass)
		float lh = t.b * hgt;
		if (look.r + look.g + look.b > 0.01) {
			c.rgb = mix(c.rgb, px_paint(c.rgb, look.rgb, lh), glows);
		}
		float wr = floor(look.a * 255.0 + 0.5);
		c.rgb = mix(c.rgb, px_wear(c.rgb, n, lh, local_x, base.xz, wp_true.xz, floor(wr / 16.0) / 15.0, mod(wr, 16.0) / 15.0), glows);
	}
#endif
	vec3 albedo = min(c.rgb * gain, vec3(1.0)) * (1.0 - 0.22 * crushed);      // run-over plants: bruised, a little darker
#ifdef CUT
	if (car.z * car.z + car.w * car.w > 0.5 && abs(tp.y - car_y) < 0.35) {
		vec2 cr = tp.xz - car.xy;
		vec2 cq = abs(vec2(cr.x * car.z - cr.y * car.w, cr.x * car.w + cr.y * car.z)) - vec2(2.9, 1.5);
		float cd = length(max(cq, vec2(0.0))) + min(max(cq.x, cq.y), 0.0);
		albedo *= 1.0 - 0.62 * (1.0 - smoothstep(-0.7, 0.75, cd));
	}
#endif
	albedo *= 1.0 - 0.15 * snowy * stiff;
	float nk = snowy * 0.8 * smoothstep(0.05, 0.35, (sun_color.b - sun_color.r) / max(sun_color.b, 0.001));      // (grey by night, as the snow it stands in)
	albedo = mix(albedo, vec3(dot(albedo, vec3(0.3, 0.59, 0.11))) * vec3(1.0, 0.95, 0.80), nk);
	albedo *= mix(vec3(1.0), vec3(0.92, 1.03, 1.24), snowy * smoothstep(0.35, 0.75, (sun_color.r - sun_color.b) / max(sun_color.r, 0.001)));
	vec3 o = albedo;
	if (lit > 0.5) {
		// V3 drama: a low sun marches long and flat, so a picture's own small height error would shade its own roof;
		// read the light a little above the surface (more the lower the sun)
#ifdef CUT
		float sbias = 0.05;
#else
		float sbias = 0.35 + 1.1 * (1.0 - smoothstep(0.25, 0.7, sun_dir.y));
#endif
#ifdef CUT
		// under the (cut away) roof it is shade: the room is lit by its own lamps, the stove and the doorway
		vec4 rb = storey_y > -9.0e4 && wi_t.w < 1.5 ? house_box + vec4(-0.5, -0.5, 0.5, 0.5) : wi_box;      // (the box is wider than the house where things before it give way)
		float rb_in = min(min(tp.x - rb.x, rb.z - tp.x), min(tp.z - rb.y, rb.w - tp.z));                      // how far inside its walls
		bool indoor = rb_in > 0.3;
		bool wing = room_half > 0.1 && abs(tp.z - base.z) > room_half;
		indoor = indoor && !wing;
		bool cut_wall = false;
		vec3 cut_lp = wp;
		if (tp.y < storey_y - 0.2 && wi_t.w < 1.5) {
			// below the open storey: the shaft of its stairs is indoors, everything else is the front of the house in the street
			indoor = rb_in > 0.95;
			if (!indoor) {
				// its two near walls (clear of its own cells in the shade buffer), as smooth as when the house is shut (relief)
				bool sw = house_box.w - tp.z < tp.x - house_box.x;
				float outw = sw ? tp.z - house_box.w : house_box.x - tp.x;
				if (outw > 0.35) {
					cut_lp = tp + vec3(0.0, 0.4, 0.0);
				} else {
					cut_lp = qpos + fwd_t * (sw ? (house_box.w - qpos.z) / fwd_t.z : (house_box.x - qpos.x) / fwd_t.x);
					cut_lp += (sw ? vec3(0.0, 0.0, 1.0) : vec3(-1.0, 0.0, 0.0)) * (0.45 + hf_rect.z / float(textureSize(hf_top, 0).x) * 1.5);
				}
				cut_wall = true;
			}
		}
		float vis = indoor ? 0.0 : cut_wall ? px_wall_sun(cut_lp, wall_y0, FRAGCOORD.xy) * cloud_shade(cut_lp.xz) : px_sun(wp + vec3(0.0, sbias, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy) * cloud_shade(wp.xz);
		if (wing) {
			vis = smoothstep(2.6, 3.4, tp.y - base.y) * cloud_shade(wp.xz);      // (the shade buffer is too coarse for her own wings on themselves)
		}
#else
		float vis;
		if (mover > 0.5) {
			// Grigor 12-25 video: the driving rover (and the flying Brask) blinked between a darker and a brighter
			// shade. Their one light point read the still shade mask, which is redrawn every couple of seconds and
			// still holds their own shadow (and own height) from where they were: in and out of their own old shadow.
			// A moving sprite marches live instead, from just above its own top, at three points across it, so a real
			// tree or rock shadow comes over it gradually as it drives in, and its own old shadow can't touch it.
			vec3 L2 = normalize(vec3(-sun_dir.z, 0.0, sun_dir.x) + vec3(0.0001, 0.0, 0.0));
			float occ3 = 0.0;
			for (int si = -1; si <= 1; si++) {
#ifdef RIG
				vec3 sp = rig_at + vec3(0.0, 2.9, 0.0) + L2 * float(si) * 2.2;
#else
				vec3 sp = base + vec3(0.0, min(hgt, 14.0) * 0.8 + 0.6, 0.0) + L2 * float(si) * clamp(psize * 0.3, 0.8, 6.0);
#endif
				vec2 suv = (sp.xz - hf_rect.xy) / hf_rect.z;
				if (hf_mode > 0.5 && suv.x > 0.01 && suv.y > 0.01 && suv.x < 0.99 && suv.y < 0.99) {
					occ3 += max(hf_march_hard(sp, vec3(0.0, 1.0, 0.0)), ss_shadow(sp, vec3(0.0, 1.0, 0.0)));
				}
			}
			vis = (1.0 - occ3 / 3.0) * cloud_shade(base.xz);
#ifdef RIG
			vis = (1.0 - occ3 / 3.0) * cloud_shade(rig_at.xz);
#endif
		} else if (front <= 0.01 && stiff > 0.5 && hgt > 3.0) {
			// big solid pictures (the parked Brask, rocks, the arch) carry their own shading baked in, like the
			// references: marched pixel by pixel against their own top-down heights, the low sun split the pods and
			// hull into pale and dark blots (Grigor 12-21 "white shadows on the ship"). The whole picture takes one
			// light: in the open, or in the shade of something taller (a mesa, a cliff at dusk).
			// Grigor 12-22 flight video ("flickering"): the flying Brask flashed between lit and shaded over the forest.
			// Her one sample point sat high above the trees but read the ground's still shade mask (the dappled
			// shadows under the canopy), so she took every tree shadow she passed over. A point well above everything
			// under it is in the sun (only the clouds shade it).
			vec3 sp = base + vec3(0.0, hgt + 1.0, 0.0);
			vec2 suv = (sp.xz - hf_rect.xy) / hf_rect.z;
			bool high = hf_mode > 0.5 && suv.x > 0.0 && suv.y > 0.0 && suv.x < 1.0 && suv.y < 1.0 && sp.y > hf_receiver(suv, sp.xz) + 4.0;
			vis = (high ? 1.0 : px_sun(sp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy)) * cloud_shade(base.xz);
		} else {
			vec3 lp = wp + vec3(0.0, sbias, 0.0);
			vec2 luv = (lp.xz - hf_rect.xy) / hf_rect.z;
			// shadow audit 12-22: a solid prop's pixel standing well above the buffer's top surface under it (a
			// solar panel's edge over the ground beside it) read the ground's still shade mask there, i.e. its own
			// shadow, in blocks. Such points march for real.
			if (stiff > 0.5 && !stand_out && hgt > 0.5 && hf_mode > 0.5 && luv.x > 0.02 && luv.y > 0.02 && luv.x < 0.98 && luv.y < 0.98
					&& lp.y > hf_receiver(luv, lp.xz) + 0.9) {
				vis = (1.0 - max(hf_march_hard(lp, vec3(0.0, 1.0, 0.0)), ss_shadow(lp, vec3(0.0, 1.0, 0.0)))) * cloud_shade(wp.xz);
			} else if (stand_out) {
				// Grigor 12-23 NOTE ("weird shadow casting on the building"): a building's light point stood out in front of
				// it, the same for a whole screen column, so neighbours' shadows fell on its walls in vertical bands. Its
				// walls now take their true point, stepped out along the wall's own normal (and up) so the march clears
				// the building's own cell. People's shadows are read there too; a wall facing the sun loses more light
				// than the ground does, so their share is eased to read as the same shadow.
				// (the wall as a whole, from nine dots: the joint between two bricks faces up for one dot, read the shade like
				// a roof would and stood there as a bright speck on a shaded wall)
				vec2 mxy = nsum / 9.0 * 2.0 - 1.0;
				mxy.x *= sign(nflip + 0.0001);
				vec3 nm = normalize((INV_VIEW_MATRIX * vec4(mxy, sqrt(max(0.0, 1.0 - dot(mxy, mxy))), 0.0)).xyz);
				vec3 nw = normalize(vec3(nm.x, 0.0, nm.z) + vec3(0.0, 0.001, 0.0));
				if (relief > 0.5) {
					nw = nm.z > -nm.x ? vec3(0.0, 0.0, 1.0) : vec3(-1.0, 0.0, 0.0);      // (street blocks have two walls in view: every pixel of one steps out the same way)
				}
				bool ledge = false;          // an awning, a balcony: it stands out from the wall and takes the sun on its own top
				if (relief > 0.5) {
					// the wall itself, where the eye's line meets it: the baked height comes in steps of 9 cm, and those steps
					// read the shade beside an awning's edge as rows of dots
					bool sw = nw.z > 0.5;
					float at_w = sw ? base.z + half_w.y : base.x - half_w.x;
					float outw = sw ? wp_true.z - at_w : at_w - wp_true.x;
					ledge = outw > 0.35 && outw < 4.0;
					if (abs(outw) < 1.5 && !ledge) {
						wp_true = qpos + fwd_t * (sw ? (at_w - qpos.z) / fwd_t.z : (at_w - qpos.x) / fwd_t.x);
					}
				}
				vec3 tlp = wp_true + nw * (0.45 + hf_rect.z / float(textureSize(hf_top, 0).x) * 1.5) + vec3(0.0, sbias * 0.5, 0.0);
				if (ledge) {
					tlp = wp_true + vec3(0.0, 0.4, 0.0);
				}
				// roofs (normal up): their own true point, lifted clear of the cell it is the top of. (Until 12-31 they read the
				// point in front of the wall below them, so half a flat roof lay in the shade of something down on the street)
				float up = smoothstep(0.55, 0.85, min(n.y, nm.y));
				float v;
				if (relief < 0.5 && hf_mask_rect.w > 1.0 && up < 0.5) {
					// 01-01: every house reads how high the shade stands on its wall from the still picture, like a city street's:
					// a neighbour's edge climbs the wall in one clean line, and nothing is marched
					v = px_wall_sun(tlp, hf_mask_rect.w - 1000.0, FRAGCOORD.xy);
				} else if (relief > 0.5 && up < 0.5) {
					v = px_wall_sun(tlp, wall_y0, FRAGCOORD.xy);
				} else {
					v = px_sun_np(wp_true + vec3(0.0, sbias + 0.35, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
					if (relief < 0.5) {
						v = mix(px_sun_np(tlp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy), v, up);
					}
				}
				if (up < 0.9 && nm.y < 0.85 && dot(nw, sun_dir) < 0.0) {
					v = 0.0;                          // (a wall with its back to the sun, its joints and all)
				}
				vis = v * (1.0 - 0.62 * pp_shadow(wp_true + vec3(0.0, 0.05, 0.0))) * cloud_shade(wp.xz);
			} else {
				vis = px_sun(lp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy) * cloud_shade(wp.xz);
				for (int i = 0; paving > 0.5 && i < 6; i++) {
					// a house that gave way leaves its shade a little lighter: the alley behind it is there to be seen
					vis = max(vis, 0.24 * gone[i].z * (1.0 - smoothstep(9.0, 15.0, distance(gone[i].xy, wp.xz))));
				}
			}
		}
#endif
#ifdef RIG
		float under_roof = clamp(in_room - 1.0, 0.0, 1.0) * wi_t.x;
		vis *= 1.0 - under_roof;
#endif
		// lamps never burn a picture white (a lamp right by a pixel's true point blew out to a white spot)
#ifdef CUT
		vec3 lamp_at_p = tp;
#else
		vec3 lamp_at_p = stand_out && n.y < 0.6 ? wp_true + normalize(vec3(n.x, 0.001, n.z)) * 0.55 : (stand_out ? wp_true : wp);      // (a wall sees the lamps its foot sees)
#endif
		vec3 lamps = lamp_light(wp, n) + glow_light_m(wp, n, TIME, lamp_mask(lamp_at_p));
		lamps = lamps / (1.0 + 0.6 * max(max(lamps.r, lamps.g), lamps.b));
		o = paint_light(albedo, n, vis) * cave_dim() + albedo * lamps;
		// bounce light: sunlit ground throws warm light back up onto walls and undersides, strongest near the ground
		float low = 1.0 - smoothstep(0.0, 5.0, t.b * hgt);
		float sun_up = clamp(sun_dir.y * 1.4, 0.0, 1.0);
		o += albedo * sun_color.rgb * mix(vec3(0.26, 0.208, 0.151), vec3(0.075, 0.09, 0.11), snowy) * (1.0 - max(n.y, 0.0)) * (0.35 + 0.65 * low) * sun_up * stiff * cave_dim();
#ifdef RIG
		o += albedo * vec3(0.80, 0.74, 0.64) * 0.62 * (0.55 + 0.45 * max(n.y, 0.0)) * under_roof;      // the room's ceiling panels, as CUT below
#endif
		o += px_rim(albedo, n, INV_VIEW_MATRIX[2].xyz, vis) * (0.15 + 0.85 * stiff) * (1.0 - 0.85 * snowy) * cave_dim();
		if (px_rich.x > 0.5 && stiff > 0.5) {
			// what shines: glass and solar cells mirror the sky in slanting bands, bare metal and painted roofs take a sheen
			float glass = smoothstep(0.02, 0.09, c.b - c.r) * (1.0 - smoothstep(0.30, 0.50, dot(c.rgb, vec3(0.333))));
			float grey = (1.0 - smoothstep(0.05, 0.13, max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)))) * smoothstep(0.5, 0.9, n.y);
			vec3 wq = wp;
			float band = px_noise(vec2(dot(wq, vec3(0.50, 0.85, 0.28)) * 0.9, 3.0)) * 0.65 + px_noise(vec2(dot(wq, vec3(0.50, 0.85, 0.28)) * 2.7, 9.0)) * 0.35;
			vec3 skyc = mix(sky_color.rgb * 1.5, sun_color.rgb, 0.25 + 0.45 * (1.0 - smoothstep(0.2, 0.7, sun_dir.y)));
			float dayk = 1.0 - 0.75 * px_rich.y;
			o += skyc * glass * (smoothstep(0.50, 0.66, band) * 0.24 + 0.06) * dayk;
			vec3 hv = normalize(sun_dir + normalize(INV_VIEW_MATRIX[2].xyz));
			float sp = pow(clamp(dot(n, hv), 0.0, 1.0), 22.0);
			o += sun_color.rgb * sp * (glass * 0.5 + grey * 0.22) * vis;
			o += skyc * grey * 0.07 * (0.5 + band) * dayk;
		}
#ifdef CUT
		o += albedo * vec3(0.12, 0.135, 0.18) * wi_t.y * (1.0 - 0.8 * wi_t.z);      // in the cave: a faint cool fill, so the rock still reads past the lamps (deep parts: almost none, wi_t.z)
		// Grigor 12-21 (NOTE from Halden at dawn): "the interior of the buildings seem dark even when there is lighting
		// in there. Like there isn't ceiling light". Rooms get the even light of their ceiling panels, whatever the
		// hour: strongest on floors and tops, a little less by the walls; the wall lamps stay as warm pools on top.
		if (indoor && wi_t.y < 0.5) {
			float k = (0.72 + 0.28 * smoothstep(0.3, 2.5, rb_in)) * (0.55 + 0.45 * max(n.y, 0.0));
			o += albedo * vec3(0.80, 0.74, 0.64) * 0.62 * k * wi_t.x;
		}
#endif
	}
#ifdef RIG
	if (rig_over > 0.0 && rig_over < 0.06 + 0.10 * rig_water.z) {
		// the white line where the water meets her: broken, whiter the faster she goes
		float fr2 = px_noise(vec2(dot(qpos.xz, vec2(3.1, -3.1)), floor(TIME * 6.0)));
		vec3 froth = (sun_color.rgb * 0.42 * max(sun_dir.y + 0.3, 0.15) + sky_color.rgb * 0.60) * vec3(0.95, 1.0, 1.02);
		o = mix(o, froth, step(0.62 - 0.45 * rig_water.z, fr2) * (0.45 + 0.4 * rig_water.z));
	}
#endif
	// windows, door lamps and signs (baked glow mask = 1 - nh alpha): warm light from inside, on as dusk falls
	float gm = (1.0 - t.a) * step(0.9, c.a);       // never on a sprite's filtered edge (bright rims at night)
	if (gm > 0.01) {
#ifdef CUT
		if (wi_t.y > 0.5) {
			// the cave (12-30): what glows is in the rock. Its own light is added to the lit stone, breathes slowly and never
			// all together, and comes up where a lamp is on it (it drinks light)
			float drunk = clamp(dot(lamp_light(wp, n), vec3(0.6)), 0.0, 1.0);
			float br = 0.86 + 0.14 * sin(TIME * 0.7 + tp.x * 0.9 + tp.z * 1.3) * sin(TIME * 0.31 + tp.z * 0.7);
			o += albedo * (0.35 + albedo) * gm * br * (1.15 + 0.55 * drunk);
		} else {
			o = mix(o, albedo * 1.3 + vec3(1.0, 0.74, 0.42) * 0.25, gm);       // indoor lamps, screens: always on, in their own colour
		}
#elif defined(RIG)
		o = mix(o, albedo * (1.1 + 0.5 * night), gm * max(0.45 * lamp_k, smoothstep(0.15, 0.6, night) * lamp_k));      // her own lamps, in their own colours
#ifdef KIT
		if (c.r > c.g * 2.0) {
			o = mix(o, vec3(1.0, 0.25, 0.16), gm * kit_wear.w);          // brake lights
		}
#endif
#else
		o = mix(o, albedo * 0.35 + vec3(1.0, 0.74, 0.42) * 1.15, gm * smoothstep(0.15, 0.6, night));
#endif
	}
#ifndef CUT
	if (inside > 0.5) {
		o += albedo * vec3(0.12, 0.135, 0.18) * wi_t.y * (1.0 - 0.8 * wi_t.z);      // the cave's faint cool fill (as CUT)
	} else {
		o *= 1.0 - 0.94 * wi_t.y;           // in the cave: the world outside is dark
		o *= 1.0 - 0.88 * clamp(wi_t.w - 1.0, 0.0, 1.0);      // and round a cellar
	}
#endif
#ifndef CUT
	// Grigor 12-24 forest drive: "the trees are hard to read, hard to tell apart and the pixels just mix up together".
	// Tall pictures (trees) now read apart: each tree its own tone, the ones in front of the view's focus a step
	// darker (a foreground layer) and those behind it a touch hazier, so overlapping crowns separate into layers.
	// (never on a moving sprite: Grigor 12-25 video + "Yes it did a little", the rover and the flying Brask flickered
	// darker/brighter and pink/green: their tone was hashed from where they stood, a new tone every half metre)
	if (px_focus.w > 0.0 && hgt > 4.0 && inside < 0.5 && mover < 0.5) {
		float tv = px_hash(floor(base.xz * 2.0 + 0.5));
		o *= 1.0 + (tv - 0.5) * 0.28 * px_focus.w;
		o.rg *= 1.0 + (px_hash(floor(base.zx * 2.0) + 7.0) - 0.5) * vec2(0.08, -0.06) * px_focus.w;
		vec3 Bv = normalize(INV_VIEW_MATRIX[2].xyz);
		float dd = dot((base - px_focus.xyz).xz, normalize(Bv.xz));      // + = between the focus and the camera
		o *= 1.0 - 0.22 * px_focus.w * smoothstep(1.5, 9.0, dd);
		o = mix(o, o * 0.7 + sky_color.rgb * 0.3, 0.32 * px_focus.w * smoothstep(1.0, 16.0, -dd));
	}
#endif
	ALBEDO = px_grade(o, far_k);
#endif
#endif
}
