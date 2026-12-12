// One shader for every small flying thing (dust puffs, grains, droplets, breath, blast dust).
// Nothing is simulated on the CPU: each instance stores where and when it was born and the shader
// works out where it is now. In air it slows down and drifts with the wind; in vacuum it flies a
// clean arc and lands (Pell). Instance data (the transform is used as 12 plain numbers):
//   origin = birth position      column x = birth velocity
//   column y = (birth time, life, start size)      column z = (end size, air drag, kind)
//   COLOR = colour + opacity     CUSTOM = (gravity, ground height, wind share, seed)
// kind 0 soft puff, 1 grain (lands and lies), 2 droplet
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;

#include "res://shaders/light_common.gdshaderinc"

uniform float now = 0.0;
uniform vec3 wind = vec3(0.0);
uniform float mpp = 0.02;       // metres per screen pixel (so tiny grains never vanish)

varying vec4 v_col;
varying float v_kind;

void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 a = MODEL_MATRIX[1].xyz;
	vec3 b = MODEL_MATRIX[2].xyz;
	float life = max(a.y, 0.001);
	float t = now - a.x;
	float u = clamp(t / life, 0.0, 1.0);
	float k = b.y;
	float kind = b.z;
	float g = INSTANCE_CUSTOM.x;
	float gy = INSTANCE_CUSTOM.y;
	float size = mix(a.z, b.x, sqrt(u));
	float alpha = COLOR.a;
	vec3 pos;
	if (k > 0.001) {
		vec3 term = wind * INSTANCE_CUSTOM.z + vec3(0.0, -g / k, 0.0);
		float e = (1.0 - exp(-k * t)) / k;
		pos = p0 + term * t + (v0 - term) * e;
		if (kind < 0.5) {
			alpha *= smoothstep(0.0, 0.1, u) * (1.0 - u);
			pos.y = max(pos.y, gy + size * 0.3);
		} else {
			alpha *= 1.0 - smoothstep(0.7, 1.0, u);
			pos.y = max(pos.y, gy + 0.01);
		}
	} else {
		// vacuum: a clean arc, then the grain lies where it fell and fades
		float h0 = max(p0.y - gy, 0.0);
		float tl = (v0.y + sqrt(v0.y * v0.y + 2.0 * g * h0)) / max(g, 0.01);
		float tt = min(t, tl);
		pos = p0 + v0 * tt + vec3(0.0, -0.5 * g * tt * tt, 0.0);
		pos.y = max(pos.y, gy + 0.01);
		alpha *= 1.0 - smoothstep(tl, life, t);
		if (kind < 0.5) {
			alpha *= smoothstep(0.0, 0.1, u);
		}
	}
	float min_px = kind < 0.5 ? 3.0 : 1.6;
	size = max(size, mpp * min_px);
	if (t < 0.0 || t > life) {
		size = 0.0;
	}
	vec3 vp = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	vp.xy += VERTEX.xy * size;
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_col = vec4(paint_light(COLOR.rgb, vec3(0.0, 1.0, 0.0), 1.0), alpha);
	v_kind = kind;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float m = v_kind < 0.5 ? smoothstep(1.0, 0.15, d) : smoothstep(1.0, 0.55, d);
	ALBEDO = v_col.rgb;
	ALPHA = v_col.a * m;
}
