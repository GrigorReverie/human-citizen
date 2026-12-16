// The planet's land beyond the streamed 3D patch: a ring-clipmap mesh that follows the ship, its heights and biome
// colours read from the baked planet maps (tools/bake_planet.gd: world/planet/baked/planet_h.png 16-bit height,
// planet_c.png biome colour, 2048 px over the 1,000 km map). Same painted light as the near ground.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled;

#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"
#include "res://shaders/far_cover.gdshaderinc"

global uniform vec4 lod_px;            // x = render px per metre (foliage.gd sets it every frame)

uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform sampler2D cmap : filter_linear, repeat_disable;
uniform vec2 anchor = vec2(0.0);       // map metres of local (0, 0)
uniform float h0 = 160.0;              // map height of local (0, 0)
uniform vec2 centre = vec2(0.0);       // snapped centre of this ring (local m)
uniform float width = 3072.0;          // ring side (m)
uniform float lvl = 0.0;
uniform vec2 focus = vec2(0.0);        // the captain / ship (local m)
uniform float hole = 950.0;            // the streamed ground covers this radius round the focus
uniform vec3 prev = vec3(0.0, 0.0, 0.0);   // centre x, z and half width of the next finer ring (0 = none)
const float SIZE = 1000000.0;
const float PX = 2048.0;

// chart colours (planet_map.gd BIOMES) and their ground palettes (planet_window.gd PALETTES[0]), same order
const vec3 CHART[8] = vec3[8](vec3(0.247, 0.435, 0.478), vec3(0.914, 0.929, 0.941), vec3(0.239, 0.353, 0.271), vec3(0.604, 0.580, 0.518),
	vec3(0.851, 0.827, 0.769), vec3(0.659, 0.341, 0.231), vec3(0.788, 0.651, 0.420), vec3(0.639, 0.604, 0.345));
const vec3 GROUND[8] = vec3[8](vec3(0.722, 0.659, 0.537), vec3(0.910, 0.925, 0.937), vec3(0.435, 0.455, 0.337), vec3(0.612, 0.592, 0.541),
	vec3(0.863, 0.839, 0.784), vec3(0.722, 0.416, 0.275), vec3(0.827, 0.647, 0.420), vec3(0.722, 0.643, 0.408));

varying vec3 wpos;
varying vec3 nrm;

float hraw(ivec2 p) {
	p = clamp(p, ivec2(0), ivec2(2047));
	vec4 t = texelFetch(hmap, p, 0) * 255.0;
	return (t.r * 256.0 + t.g) / 65535.0 * 4400.0 - 400.0;
}

float hmap_at(vec2 m) {
	vec2 q = (m + 0.5 * SIZE) / SIZE * PX - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	float a = hraw(i), b = hraw(i + ivec2(1, 0)), c = hraw(i + ivec2(0, 1)), d = hraw(i + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec2 w = centre + VERTEX.xz * width;
	vec2 m = w + anchor;
	float h = max(hmap_at(m), 0.0);
	float e = 244.0;
	float hx = max(hmap_at(m + vec2(e, 0.0)), 0.0) - max(hmap_at(m - vec2(e, 0.0)), 0.0);
	float hz = max(hmap_at(m + vec2(0.0, e)), 0.0) - max(hmap_at(m - vec2(0.0, e)), 0.0);
	nrm = normalize(vec3(-hx / (2.0 * e), 1.0, -hz / (2.0 * e)));
	float dist = length(w - focus);
	// the baked map misses a few metres of fine detail: sit a little under the streamed ground where they meet
	float drop = 2.0 * (1.0 - smoothstep(hole, 4000.0, dist)) + 1.5 * lvl;
	wpos = vec3(w.x, h - h0 - drop, w.y);
	VERTEX = wpos;
}

void fragment() {
	vec2 d = wpos.xz - focus;
	if (length(d) < hole) discard;
	if (prev.z > 0.0 && max(abs(wpos.x - prev.x), abs(wpos.z - prev.y)) < prev.z * 0.97) discard;
	vec2 m = wpos.xz + anchor;
	vec3 disp = texture(cmap, (m + 0.5 * SIZE) / SIZE).rgb;
	// the baked map holds the biome's CHART colour; the near ground uses the biome's ground palette (planet_window.gd PALETTES[0]),
	// so swap one for the other here (soft nearest match, so biome borders still blend)
	vec3 gsum = vec3(0.0);
	float wsum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 dc = disp - CHART[i];
		float wgt = exp(-dot(dc, dc) * 60.0);
		gsum += wgt * GROUND[i];
		wsum += wgt;
	}
	vec3 gdisp = wsum > 1e-4 ? gsum / wsum : disp;
	vec3 base = pow(gdisp, vec3(2.2));
	// the near ground's own recipe (terrain.gdshader: same noises on the same local metres, so the pattern runs straight across
	// the edge), with the biome's chart colour as the base; ground that is not steep gets no gravel
	vec2 p = wpos.xz;
	float n1 = wx_noise(p * 0.035);
	float n2 = wx_noise(p * 0.13 + 11.0);
	float n3 = wx_noise(p * 0.9 + 5.0);
	float n4 = wx_noise(p * 3.7);
	vec3 nn = normalize(nrm);
	float grav = clamp(length(nn.xz) / max(nn.y, 0.2) * 2.2, 0.0, 1.0);
	const vec3 SAND = vec3(0.827, 0.647, 0.42);
	const vec3 LW = vec3(0.299, 0.587, 0.114);
	vec3 pal = mix(SAND, vec3(0.878, 0.788, 0.635), smoothstep(0.5, 0.8, n1) * 0.55);
	pal = mix(pal, vec3(0.604, 0.373, 0.243), smoothstep(0.45, 0.9, n2 * 0.5 + n1 * 0.5) * 0.3);
	pal = mix(pal, vec3(0.647, 0.518, 0.4), clamp(grav * (0.5 + 0.9 * n3), 0.0, 1.0));
	vec3 col = base * clamp(dot(pal, LW) / dot(SAND, LW), 0.35, 1.5);
	float ppm = lod_px.x;
	col *= 1.0 + (0.94 + 0.12 * n4 - 1.0) * smoothstep(1.5, 4.0, ppm);     // the fine grain only where a pixel is smaller than it
	col = far_veg(p, col, gdisp, ppm);
	ALBEDO = paint_light(col, nn, 1.0);
}
