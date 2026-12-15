// The planet's land beyond the streamed 3D patch: a ring-clipmap mesh that follows the ship, its heights and biome
// colours read from the baked planet maps (tools/bake_planet.gd: world/planet/baked/planet_h.png 16-bit height,
// planet_c.png biome colour, 2048 px over the 1,000 km map). Same painted light as the near ground.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled;

#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"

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
	float drop = 9.0 * (1.0 - smoothstep(hole, 4000.0, dist)) + 1.5 * lvl;
	wpos = vec3(w.x, h - h0 - drop, w.y);
	VERTEX = wpos;
}

void fragment() {
	vec2 d = wpos.xz - focus;
	if (length(d) < hole) discard;
	if (prev.z > 0.0 && max(abs(wpos.x - prev.x), abs(wpos.z - prev.y)) < prev.z * 0.97) discard;
	vec2 m = wpos.xz + anchor;
	vec3 base = pow(texture(cmap, (m + 0.5 * SIZE) / SIZE).rgb, vec3(2.2));
	float g = wx_noise(m / 900.0) * 0.5 + wx_noise(m / 230.0) * 0.3 + wx_noise(m / 60.0) * 0.2;
	vec3 col = base * (0.86 + 0.26 * g) * vec3(1.35, 1.25, 0.95);   // the near ground's mask light lifts the biome colour; match it
	ALBEDO = paint_light(col, normalize(nrm), 1.0);
}
