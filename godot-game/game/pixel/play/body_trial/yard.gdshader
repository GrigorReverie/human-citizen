// The trial yard's own things (steps, ramp, crates, patches of ground), painted on the spot in the game's pixels and
// light. kind: 0 concrete, 1 planks, 2 ribbed metal, 3 mud, 4 snow, 5 ice, 6 water
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"
uniform int kind = 0;
uniform vec3 size = vec3(1.0);
uniform vec3 tint = vec3(1.0);
varying vec3 at;
varying vec3 nn;
varying vec3 loc;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	loc = VERTEX;
}

void fragment() {
	vec2 uv = nn.y > 0.5 ? at.xz : (abs(nn.x) > 0.5 ? at.zy : at.xy);
	uv = floor(uv * 32.0) / 32.0;
	float g = n2(uv * 3.0) * 0.5 + n2(uv * 11.0) * 0.3 + h2(uv * 7.0) * 0.2;
	vec3 c = vec3(0.70, 0.66, 0.58);
	vec3 n = nn;
	if (kind == 0) {
		c *= 0.86 + 0.24 * g;
		vec3 e = size * 0.5 - abs(loc);
		float rim = nn.y > 0.5 ? min(e.x, e.z) : e.y;
		c *= rim < 0.035 ? (nn.y > 0.5 ? 1.16 : 1.10) : 1.0;                       // worn bright edges
		c = mix(c, vec3(0.78, 0.60, 0.36), 0.45 * smoothstep(0.55, 0.8, n2(uv * 1.3 + 4.0)) * step(0.5, nn.y));   // sand lies on it
		c *= nn.y < 0.5 ? mix(0.72, 1.0, smoothstep(-size.y * 0.5, -size.y * 0.5 + 0.35, loc.y)) : 1.0;
		c *= n2(uv * 5.0 + 20.0) > 0.86 ? 0.84 : 1.0;
	} else if (kind == 1) {
		float b = nn.y > 0.5 ? uv.x : uv.y;
		float id = floor(b / 0.19);
		c = vec3(0.56, 0.40, 0.25) * (0.80 + 0.30 * h2(vec2(id, 3.0))) * (0.90 + 0.20 * n2(vec2(nn.y > 0.5 ? uv.y * 2.0 : uv.x * 2.0, b * 26.0)));
		c *= fract(b / 0.19) < 0.13 ? 0.52 : 1.0;
		vec3 e = size * 0.5 - abs(loc);
		float rim = nn.y > 0.5 ? min(e.x, e.z) : min(e.y, abs(nn.x) > 0.5 ? e.z : e.x);
		if (rim < 0.085) { c = vec3(0.60, 0.45, 0.29) * (0.9 + 0.2 * g) * (rim > 0.060 ? 0.60 : 1.0); }
	} else if (kind == 2) {
		float b = abs(nn.x) > 0.5 ? uv.x : uv.x;
		float s = sin(b * 6.2831 / 0.16);
		c = tint * (0.90 + 0.12 * g) * (nn.y > 0.5 ? 1.0 : 1.0 + 0.16 * s);
		vec3 e = size * 0.5 - abs(loc);
		float rim = nn.y > 0.5 ? min(e.x, e.z) : min(e.y, abs(nn.x) > 0.5 ? e.z : e.x);
		if (rim < 0.07) { c = tint * 0.80 * (rim > 0.045 ? 0.65 : 1.08); }
		c = mix(c, vec3(0.50, 0.27, 0.14), 0.6 * smoothstep(0.66, 0.84, n2(uv * 2.3 + 9.0)));
	} else {
		// a patch with a ragged rim
		vec2 q = loc.xz / (size.xz * 0.5);
		float r = length(pow(abs(q), vec2(3.0)));
		if (r > 0.86 + 0.30 * (n2(uv * 1.9) - 0.5) + 0.14 * (n2(uv * 7.0) - 0.5)) {
			discard;
		}
		float rim = smoothstep(0.55, 0.9, r);
		if (kind == 3) {
			float w = n2(uv * 1.7 + 2.0);
			c = mix(vec3(0.34, 0.22, 0.14), vec3(0.24, 0.155, 0.105), smoothstep(0.35, 0.6, w)) * (0.88 + 0.26 * g);
			c = mix(c, vec3(0.44, 0.40, 0.38), 0.5 * smoothstep(0.66, 0.72, n2(uv * 2.6 + 7.0)));
			c = mix(c, vec3(0.55, 0.38, 0.22), rim * 0.6);
		} else if (kind == 4) {
			c = vec3(0.70, 0.74, 0.82) * (0.90 + 0.12 * g);
			c *= n2(uv * 1.4 + 11.0) > 0.60 ? 0.95 : 1.0;
			c *= h2(floor(uv * 32.0)) > 0.985 ? 1.16 : 1.0;
			n = normalize(vec3((n2(uv * 2.0 + 0.3) - n2(uv * 2.0)) * 1.4, 1.0, (n2(uv * 2.0 + vec2(0.0, 0.3)) - n2(uv * 2.0)) * 1.4));
			c *= rim > 0.75 ? 0.92 : 1.0;
		} else if (kind == 5) {
			c = mix(vec3(0.60, 0.76, 0.84), vec3(0.74, 0.86, 0.91), smoothstep(0.35, 0.7, n2(uv * 1.1 + uv.yx * 0.7)));
			float k = abs(n2(uv * 1.6 + 3.0) - 0.5);
			c *= 0.86;
			c = mix(c, vec3(0.80, 0.86, 0.89), 0.75 * step(k, 0.010));
			c *= abs(n2(uv * 3.3 + 8.0) - 0.5) < 0.012 ? 0.90 : 1.0;
			c = mix(c, vec3(0.74, 0.80, 0.84), 0.5 * step(0.74, n2(uv * vec2(5.0, 1.2) + 3.0)));
			c = mix(c, vec3(0.72, 0.76, 0.80), rim * 0.6);
		} else {
			float w = sin(uv.x * 9.0 + uv.y * 4.0 + TIME * 1.6 + n2(uv * 2.0 + TIME * 0.2) * 6.0);
			c = mix(vec3(0.26, 0.42, 0.48), vec3(0.40, 0.57, 0.58), rim) * (0.96 + 0.05 * w);
			c = mix(c, vec3(0.86, 0.94, 0.95), step(0.93, w) * step(0.55, n2(uv * 1.5 + TIME * 0.15)) * 0.7);
			c = mix(c, vec3(0.52, 0.38, 0.24), step(0.93, rim));
		}
	}
	float vis = sun_visibility(at + nn * 0.03, nn, FRAGCOORD.xy);
	ALBEDO = paint_light(c, n, vis) + c * lamp_light(at, n);
}
