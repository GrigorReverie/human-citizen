// the air under a street lamp: a soft skirt of light that is gone well before the ground (no second light, no line on the sand),
// with dust drifting through it. Instance scale = width, height (m); COLOR = the lamp's light
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float lit = 0.0;
uniform float night = 0.0;
varying vec3 at;
varying vec2 sz;
void vertex() {
	at = MODEL_MATRIX[3].xyz;
	sz = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 wp = at + normalize(INV_VIEW_MATRIX[0].xyz) * VERTEX.x * sz.x + vec3(0.0, (VERTEX.y - 0.5) * sz.y, 0.0) + INV_VIEW_MATRIX[2].xyz * 0.6;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp, 1.0));
}
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	float d = UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float w = mix(0.07, 0.92, pow(d, 0.85));
	float k = 1.0 - smoothstep(0.25, 1.0, abs(x) / w);
	k *= (1.0 - smoothstep(0.25, 0.92, d)) * smoothstep(0.0, 0.04, d);
	vec2 m = vec2(x * sz.x * 0.5, d * sz.y);
	float mote = 0.0;
	vec2 q = m * 2.6 + vec2(TIME * 0.22 + at.x, sin(TIME * 0.3 + at.x) * 0.5 - TIME * 0.06);
	vec2 c = floor(q);
	float r = h(c);
	vec2 o = vec2(h(c + 7.0), h(c + 19.0)) * 0.7 + 0.15;
	mote = step(0.55, r) * (1.0 - step(0.10, max(abs(fract(q).x - o.x), abs(fract(q).y - o.y)))) * (0.5 + 0.5 * sin(TIME * (1.0 + r) + r * 40.0));
	ALBEDO = COLOR.rgb / max(max(COLOR.r, COLOR.g), max(COLOR.b, 0.01)) * (k * 0.17 + mote * k * 0.32) * lit;
}
