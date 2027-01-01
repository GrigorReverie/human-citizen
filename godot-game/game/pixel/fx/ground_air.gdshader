// What lies on the ground of a land (01-01, V3Mood; Grigor of the moods: "a little less and more tied to the surface"):
// mist in the hollows and along the water, loose snow and sand that the wind drives over the open ground. A thin sheet a
// little over the real land, hidden by what stands in front of it: trees, people and ships stand out of it. Two looks at the
// noise in a pixel; the land is only asked in the corners of the sheet.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://pixel/land.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 haze = vec3(1.0);
uniform vec3 light = vec3(1.0);
uniform vec2 lies = vec2(0.0);       // how much mist, how much is blown
uniform float st = 0.0;
uniform float half_m = 40.0;         // metres from the middle of the sheet to where it has faded out
uniform vec2 mid_at = vec2(0.0);
uniform float lift = 0.35;           // metres over the ground
varying vec2 wxz;
varying float low;                   // 1 down by the water and in the hollows, 0 on the rises

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wxz = w.xz;
	float pw = land_planet(w.xz);
	low = 0.35;
	float top;
	if (pw >= 1.0) {
		vec4 g = pl_ground(w.xz);
		top = g.x;
		low = 1.0 - smoothstep(0.5, 9.0, -g.w);
	} else {
		top = land_h(w.xz);
	}
	w.y = top + lift;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

float nz(vec2 p) {
	return textureLod(noise_tex, p, 0.0).r;
}

void fragment() {
	// (sizes that go evenly into the planet's jumps of 65,536 m)
	vec2 w = wxz + vec2(st * 0.5, -st * 0.25);
	float a = 0.0;
	if (lies.x > 0.004) {
		float n = nz(w / 64.0) * 0.6 + nz(vec2(w.x + w.y, (w.y - w.x) * 2.0) / 32.0 + 0.31) * 0.4;
		a = smoothstep(0.62, 0.30, 1.0 - n + 0.30 * (1.0 - low)) * lies.x * mix(0.35, 1.0, low);
	}
	if (lies.y > 0.004) {
		// long thin streaks along the wind, in gusts
		vec2 v = vec2(wxz.x - wxz.y * 0.5, wxz.y + wxz.x * 0.5);
		float gust = smoothstep(0.50, 0.72, nz((v + vec2(st * 3.0, 0.0)) / 128.0));
		float s = nz(vec2(v.x + st * 5.0, v.y * 7.0) / 64.0 + vec2(0.0, 1.7 * nz(v.yx / 256.0))) * 0.6 + nz(vec2(v.x * 2.0 + st * 9.0, v.y * 9.0 + 23.0) / 128.0) * 0.4;
		a = max(a, smoothstep(0.52, 0.68, s) * gust * lies.y);
	}
	a = floor(a * 16.0 + 0.5) / 16.0;    // (flat steps with clean edges, like everything else painted here; they lie on the land, so they don't shimmer)
	a *= 1.0 - smoothstep(0.75, 1.0, length(wxz - mid_at) / half_m);
	ALBEDO = haze * light;
	ALPHA = a;
}
