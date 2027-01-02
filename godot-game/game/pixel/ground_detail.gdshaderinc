// The painted ground covers (01-01, Grigor: "Look at the terrain for the forest and notice we see boxy terrain compared to
// the good sand details and whatnot. Should be on par", "always consider modularity, layering and other aspects so we can
// add it all to the library"). Eight sheets of real little shapes, drawn by blender/pixel_ground/sheets.py through the game's
// own camera; what they are called, what colour they have of their own and which land lays which: pixel/library/ground_kits.gd.
// They lie at the end of the sights' picture (16 pictures is all a phone takes): four layers each, one for every size of dot.
global uniform float gs_first;           // the first layer, under 0 = not there yet (GroundSheets)
uniform vec4 gs_own[8];                  // each sheet's own colour, and how much of it stays when a land tints it

const float GS_TURF = 0.0;
const float GS_LITTER = 1.0;
const float GS_PINE = 2.0;
const float GS_SOIL = 3.0;
const float GS_STONES = 4.0;
const float GS_ROCK = 5.0;
const float GS_THATCH = 6.0;
const float GS_CRUST = 7.0;
const float GS_DOT = 0.025;              // metres a dot of the finest

// a spot of the ground in metres across and up the picture (r, u: the picture's right and up, along the ground; y: height).
// Straight on to the eye, so a slope never stretches it. It repeats every 506.85 m along x and z: whole sheets, no seam
vec2 gs_spot(vec2 nz, float y, vec2 r, vec2 u) {
	vec2 w = nz - floor(nz / 506.854) * 506.854;
	return vec2(dot(w, r), dot(w, u) * 0.5714286 + y * 0.8191520);
}

vec4 gs_tap(float sheet, float lv, vec2 p, float pxm) {
	float dot_m = GS_DOT * exp2(lv);
	vec2 t = p / dot_m;
	vec2 i = floor(t);
	vec2 f = t - i;
	float s = max(dot_m / pxm, 1.0) * 1.6;                   // crisp dots, soft only where two of them meet inside one of the screen's
	f = clamp(f * s, 0.0, 0.5) + clamp((f - 1.0) * s + 0.5, 0.0, 0.5);
	t = (i + f) / 256.0;
	return textureLod(smap, vec3(t.x, -t.y, gs_first + sheet * 4.0 + lv), 0.0);
}

// one sheet: rgb = how each dot differs from the middle colour (1 = not at all), a = how high it lies (0..1).
// The size of its dots follows the screen's (pxm metres): never finer, so nothing blinks, and no jump from one to the next
vec4 gs_sheet(float sheet, vec2 p, float pxm) {
	if (gs_first < 0.0) {
		return vec4(1.0, 1.0, 1.0, 0.5);
	}
	float l = log2(pxm * 0.8 / GS_DOT);
	float hi = clamp(floor(l) + 1.0, 0.0, 3.0);
	float lo = clamp(floor(l), 0.0, 3.0);
	vec4 a = gs_tap(sheet, hi, p, pxm);
	float k = smoothstep(0.0, 0.18, fract(l));
	if (k < 1.0 && lo != hi) {
		a = mix(gs_tap(sheet, lo, p, pxm), a, k);
	}
	return vec4(a.rgb * 2.0, a.a);
}

// the sheet in a land's colour
vec3 gs_tint(float sheet, vec3 land, vec3 rel) {
	vec4 own = gs_own[int(sheet)];
	return mix(land, own.rgb * mix(0.7, 1.3, clamp(dot(land, vec3(0.40, 0.42, 0.18)), 0.0, 1.0)), own.a) * rel;
}

// how much of an upper cover shows at a spot: k = how much of the place it has, up / down = how high the two lie there.
// What stands high in the upper one reaches furthest over the edge, so covers meet leaf by leaf and not in a blur
float gs_over(float k, float up, float down) {
	return smoothstep(0.38, 0.62, k * 1.5 - 0.25 + (up - down) * 1.0 * (1.0 - abs(k * 2.0 - 1.0)));
}

// two covers of one kind (a, and b over it where share says so)
vec4 gs_two(float a, float b, float share, vec3 land, vec2 p, float pxm) {
	if (share < 0.03) {
		vec4 g = gs_sheet(a, p, pxm);
		return vec4(gs_tint(a, land, g.rgb), g.a);
	}
	if (share > 0.97) {
		vec4 g = gs_sheet(b, p, pxm);
		return vec4(gs_tint(b, land, g.rgb), g.a);
	}
	vec4 ga = gs_sheet(a, p, pxm);
	vec4 gb = gs_sheet(b, p + vec2(3.1, 1.7), pxm);
	return mix(vec4(gs_tint(a, land, ga.rgb), ga.a), vec4(gs_tint(b, land, gb.rgb), gb.a), gs_over(share, gb.a, ga.a));
}

// flowers in clusters, one colour to a cluster (white, yellow, violet, pink), a dark dot of stem under each. g: how many
// times bigger than close up they are painted
vec3 gs_flowers(vec3 c, vec2 sv, vec2 mq, float g, float detail) {
	float fm = smoothstep(0.6, 0.8, px_noise(mq / 4.5 + 91.0));
	if (fm > 0.0) {
		vec2 fcell = vec2(0.24, 0.22) * g;
		vec2 fcid = floor(sv / fcell);
		vec2 foff = vec2(gr_hash(fcid + 71.0), gr_hash(fcid + 77.0)) * (fcell - vec2(0.07, 0.12) * g);
		vec2 fl_ = (sv - fcid * fcell - foff) / g;          // 0..: the flower's own little box
		float fon = step(gr_hash(fcid + 57.0), fm * 0.13) * step(0.0, fl_.x) * step(fl_.x, 0.05) * step(0.0, fl_.y);
		float hue = gr_hash(floor(mq / 6.0) + 3.0);
		vec3 fcol = hue < 0.3 ? vec3(0.95, 0.94, 0.86) : (hue < 0.6 ? vec3(0.97, 0.82, 0.30) : (hue < 0.85 ? vec3(0.70, 0.52, 0.86) : vec3(0.93, 0.60, 0.70)));
		c = mix(c, c * 0.6, fon * step(fl_.y, 0.05) * detail);
		c = mix(c, fcol * (0.9 + 0.15 * gr_hash(fcid + 3.0)), fon * step(0.05, fl_.y) * step(fl_.y, 0.10) * detail);
	}
	return c;
}

// ---------------------------------------------------------------------------------------------------------------- from the ship
// What a land shows over hundreds of metres (01-01, Grigor in the air: "The terrain looks repetitive from the ship view").
// The biggest pattern in the ground was 40 m wide, so a picture 400 m high held the same ten patches ten times over. Four
// wide ones, bent by each other so that no grid shows: x, y broad stretches about 230 and 100 m wide, 0..1; z the wind's
// long streaks, 0..1; w the line of a dry wash, 0..1. They are the land's own, the same at every zoom: on foot they only
// make one place a little paler, greener or barer than the next.
vec4 far_tones(vec2 nz, float b2) {
	float w1 = px_noise(nz / 230.0 + 19.0);
	float w2 = px_noise(nz / 97.0 + vec2(w1, b2) * 0.9 + 47.0);
	vec2 wp = nz + (vec2(w2, w1) - 0.5) * 70.0;
	float st = px_noise(vec2(dot(wp, vec2(0.83, 0.56)) / 120.0, dot(wp, vec2(-0.56, 0.83)) / 13.0) + 7.0);
	float r = abs(px_noise(wp / 170.0 + 5.0) - 0.5) + (b2 - 0.5) * 0.02;
	return vec4(w1, w2, st, 1.0 - smoothstep(0.004, 0.030, r));
}
