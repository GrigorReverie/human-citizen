// The animals of every land (01-01, pixel/fauna.gd). One sheet a kind, two bytes a pixel: R = number in the kind's own
// palette (0 = nothing), G = which way the surface looks (4 bits across, 4 bits up). One MultiMesh a kind.
// Instance: basis x = width (m), y = height (m), z = where the picture's lower left corner lies from the ground point
// (metres right, metres up the picture). INSTANCE_CUSTOM = its cell on the sheet in pixels (width under 0 = turned over).
// COLOR: r metres of it under water or snow (+ 8 standing along the view, 16 its near end left, 24 right), g its own shade (1 = as painted), b metres it flies over the ground, a how
// far it has come in, 0..1.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/pixel_common.gdshaderinc"

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform sampler2D pal : filter_nearest, repeat_disable;
uniform float night = 0.0;
uniform float gain = 1.3;

varying vec4 rect;
varying vec3 base;
varying vec4 own;
varying float lx;            // metres right of the ground point
varying float up;            // metres up the picture from it
varying float sunk;          // metres of it under water or snow
varying vec3 foot;           // the ground under it: half its width, how far its near feet reach down the picture, which way it stands
varying float far;
varying vec3 axr;

void vertex() {
	rect = INSTANCE_CUSTOM;
	own = COLOR;
	float way = floor(own.r / 8.0 + 0.01);
	sunk = max(own.r - way * 8.0, 0.0);
	foot = vec3(MODEL_MATRIX[0].x * 0.5, max(-MODEL_MATRIX[2].y, 0.0), way);
	base = MODEL_MATRIX[3].xyz;
	lx = MODEL_MATRIX[2].x + (VERTEX.x + 0.5) * MODEL_MATRIX[0].x;
	up = MODEL_MATRIX[2].y + VERTEX.y * MODEL_MATRIX[1].y;
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 U = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 B = normalize(INV_VIEW_MATRIX[2].xyz);
	axr = normalize(vec3(R.x, 0.0, R.z));
	// (what hangs below its ground point, a near foot, comes towards the camera so that the ground never cuts it)
	float low = max(-MODEL_MATRIX[2].y, 0.0) * (1.0 - VERTEX.y);
	vec3 wv = base + R * lx + U * up + B * (low * 1.43 + 0.35);
	vec4 vp = VIEW_MATRIX * vec4(wv, 1.0);
	far = clamp((-vp.z - 40.0) / 900.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vp;
}

vec2 cell_at(vec2 p) {
	vec2 sz = vec2(abs(rect.z), rect.w);
	if (p.x < 0.0 || p.y < 0.0 || p.x >= sz.x || p.y >= sz.y) {
		return vec2(0.0);
	}
	return texelFetch(sheet, ivec2(rect.xy + p), 0).rg;
}

void fragment() {
	vec2 sz = vec2(abs(rect.z), rect.w);
	vec2 p = vec2(rect.z < 0.0 ? 1.0 - UV.x : UV.x, UV.y) * sz;
	float fp = max(length(dFdx(p)), length(dFdy(p)));
	float o = clamp(fp * 0.25, 0.5, 2.0);
	// four looks: a soft step between its pixels close by, and the mean of what an art pixel covers from afar
	vec2 w = fp < 1.2 ? fract(p - 0.5) : vec2(0.5);
	vec2 q = fp < 1.2 ? floor(p - 0.5) + 1.0 : p;
	vec4 sum = vec4(0.0);
	vec2 nsum = vec2(0.0);
	float glow = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 s = vec2(float(i & 1), float(i >> 1));
		vec2 t = cell_at(q + (s * 2.0 - 1.0) * o);
		if (t.r > 0.001) {
			float k = (s.x > 0.5 ? w.x : 1.0 - w.x) * (s.y > 0.5 ? w.y : 1.0 - w.y);
			vec4 c = texelFetch(pal, ivec2(int(t.r * 255.0 + 0.5) - 1, 0), 0);
			sum += vec4(c.rgb, 1.0) * k;
			glow += (1.0 - c.a) * k;
			int g = int(t.g * 255.0 + 0.5);
			nsum += (vec2(float(g >> 4), float(g & 15)) / 7.5 - 1.0) * k;
		}
	}
	float hgt = up / 0.819;                                     // (the camera looks 35 degrees down)
	// (the water or the snow closes round it where it stands: nearer feet go in lower on the picture)
	float ox = clamp((UV.x - 0.5) * 2.0, -1.0, 1.0);
	float near = foot.z < 1.5 ? sqrt(max(0.0, 1.0 - ox * ox)) : (foot.z < 2.5 ? -ox : ox);
	float line = sunk - foot.y * near / 0.819 + (0.02 + 0.03 * min(foot.x, 1.0)) * (sin(lx * 9.0 + base.x * 3.0) + 0.6 * sin(lx * 23.0 + base.z * 5.0));
	if (sum.a < 0.5 || sunk > 0.02 && hgt < line || px_bayer(FRAGCOORD.xy) + 0.03 >= own.a) {
		discard;
	}
	vec3 albedo = sum.rgb / sum.a;
	albedo = albedo * gain / (1.0 + (gain - 1.0) * albedo * 1.15) * mix(vec3(0.72, 0.66, 0.62), vec3(1.0), clamp(own.g, 0.0, 1.0)) * max(own.g, 1.0);
	glow /= sum.a;
	vec2 nxy = nsum / sum.a;
	nxy.x *= sign(rect.z);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nxy, sqrt(max(0.0, 1.0 - dot(nxy, nxy))), 0.0)).xyz);
	// wet where it stands in the water
	albedo *= 1.0 - 0.35 * step(0.02, sunk) * (1.0 - smoothstep(line + 0.05, line + 0.22, hgt));
	// its light is read over its own back: never its own shade, always that of a tree or a rock it stands behind
	vec3 wp = base + axr * lx * 0.6 + vec3(0.0, max(hgt, 0.1), 0.0);
	float vis = px_sun(wp + vec3(0.0, 0.35 + 1.1 * (1.0 - smoothstep(0.25, 0.7, sun_dir.y)), 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy) * cloud_shade(wp.xz);
	vec3 lamps = lamp_light(wp, n) + glow_light(wp, n, TIME);
	lamps = lamps / (1.0 + 0.6 * max(max(lamps.r, lamps.g), lamps.b));
	vec3 c = paint_light(albedo, n, vis) + albedo * lamps;
	c += albedo * sun_color.rgb * vec3(0.24, 0.20, 0.155) * (1.0 - max(n.y, 0.0)) * clamp(sun_dir.y * 1.4, 0.0, 1.0);
	c += px_rim(albedo, n, INV_VIEW_MATRIX[2].xyz, vis);
	c = mix(c, albedo * (1.0 + 0.35 * sin(TIME * 1.3 + base.x)), glow);
	ALBEDO = px_grade(c, far);
}
