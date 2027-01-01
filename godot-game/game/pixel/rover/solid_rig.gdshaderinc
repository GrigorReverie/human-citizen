// The Outrider as one real model (trial 01-01, pixel/rover/outrider_solid.gd): every corner carries the number of the part
// it belongs to, and each part is one place and turn in the world. Nothing is mirrored, packed or looked up in a picture.
#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/pixel_common.gdshaderinc"

uniform vec4 part[99];              // 33 parts, three rows each: turn and place
uniform vec3 rig_at = vec3(0.0);    // the ground she stands on, under her middle

vec3 part_at(int i, vec3 p) {
	vec4 q = vec4(p, 1.0);
	return vec3(dot(part[i * 3], q), dot(part[i * 3 + 1], q), dot(part[i * 3 + 2], q));
}

vec3 part_dir(int i, vec3 n) {
	return vec3(dot(part[i * 3].xyz, n), dot(part[i * 3 + 1].xyz, n), dot(part[i * 3 + 2].xyz, n));
}

// where a corner lands on the screen: her middle sits on a whole art pixel, so she doesn't crawl as she rolls. Her depth is
// that of the ground under each point, as for everything that stands in the valley (people sort by their feet): along one
// line of sight the nearer point also has the nearer ground, so her own parts still cover each other rightly
vec4 rig_clip(vec3 wp, mat4 view, mat4 proj, vec2 vs, float nearer) {
	vec4 v = view * vec4(wp, 1.0);
	vec3 o = (view * vec4(rig_at, 1.0)).xyz;
	vec2 px = 2.0 / (vec2(proj[0][0], proj[1][1]) * vs);
	v.xy += (floor(o.xy / px + 0.5) * px - o.xy);
	vec4 c = proj * v;
	c.z = (proj * (view * vec4(wp.x, rig_at.y, wp.z, 1.0) + vec4(0.0, 0.0, nearer, 0.0))).z;
	return c;
}
