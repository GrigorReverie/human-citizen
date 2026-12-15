// Ropes, rope ladders and bolt hangers in the generated caves (Grigor 14:13Z 12-14: "more realistic, not glowing").
// Camera-facing ribbons drawn by CavePlace: UV.x = -1..1 across, UV.y = metres along; the ribbon's side
// direction, TANGENT = the strand's face toward the camera; UV2.x = material id (rope, hemp, wood, steel).
// Shaded as a round strand: only the cave's dim light and the helmet lamp light it, no glow of its own.
// They always draw under the captain (priority below his 30); rock the plate shows in front of them hides them,
// and they only show where he has explored.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled, blend_mix;

uniform vec3 lamp_w;                 // helmet lamp, world
uniform vec3 lamp_dw = vec3(0.0, 0.0, 1.0);
uniform float lamp_k = 0.0;
uniform vec3 cam_dw = vec3(0.0, 0.0, 1.0);   // toward the camera, world
uniform float fade = 1.0;            // 1 = deep in the cave dark, 0 = daylight
uniform float gate = 1.0;
uniform sampler2D cave_rev : filter_linear, repeat_disable;
uniform vec4 cave_rev_rect;
uniform sampler2D cave_dep : filter_nearest, repeat_disable;
uniform sampler2D cave_mask : filter_linear, repeat_disable;
uniform vec4 cave_win;
uniform vec3 cave_o;
uniform vec3 cave_cam;
uniform vec3 cave_R;
uniform vec3 cave_U;
uniform vec3 cave_D;
uniform float cave_dep0 = 150.0;
uniform float cave_depr = 300.0;

varying vec3 wq;
varying vec3 side;
varying vec3 front;      // square to the strand, turned as far toward the camera as it can

void vertex() {
	wq = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	front = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
}

void fragment() {
	float u = clamp(UV.x, -1.0, 1.0);
	// UV2.x = material: 0 worn kernmantle rope, 1 the ladder's hemp, 2 lashed wood rungs, 3 steel (display colours)
	float m = UV2.x;
	float kind = m < 1.5 ? 1.0 : (m < 2.5 ? 0.5 : 0.25);
	vec3 base = m < 0.5 ? vec3(0.70, 0.61, 0.46) : (m < 1.5 ? vec3(0.68, 0.56, 0.39) : (m < 2.5 ? vec3(0.64, 0.49, 0.33) : vec3(0.55, 0.56, 0.58)));
	float cz = sqrt(max(0.0, 1.0 - u * u));
	vec3 n = normalize(side * u + front * cz);
	vec3 L = lamp_w - wq;
	float dist = max(length(L), 0.01);
	L /= dist;
	float ndl = max(dot(n, L), 0.0);
	float cone = smoothstep(0.70, 0.92, dot(-L, normalize(lamp_dw)));
	float att = smoothstep(17.0, 5.0, dist) / (1.0 + 0.04 * dist * dist);
	float lamp = (cone * 0.85 + 0.15) * att * (0.45 + 0.55 * ndl) * lamp_k;   // wrapped: a thin strand catches light round its edge
	// surface: twisted strands on rope, grain on wood, a hard glint on metal
	float tex = 1.0;
	float spec = 0.0;
	if (kind > 0.75) {
		float s = fract(UV.y * 22.0 + u * 0.8);
		tex = 0.68 + 0.32 * smoothstep(0.0, 0.25, s) * smoothstep(1.0, 0.7, s);
		tex *= 0.92 + 0.08 * sin(UV.y * 3.1 + u * 2.0);
	} else if (kind > 0.4) {
		tex = 0.85 + 0.15 * sin(UV.y * 90.0 + u * 1.5) * sin(UV.y * 13.0);
	} else {
		vec3 h = normalize(L + normalize(cam_dw));
		spec = pow(max(dot(n, h), 0.0), 24.0) * lamp * 0.9;
	}
	vec3 amb = vec3(0.64, 0.63, 0.70) * (0.6 + 0.4 * cz);     // the same dim cave tone the explored rock keeps
	vec3 c = base * tex * (amb + vec3(1.0, 0.88, 0.7) * lamp * 1.5) + vec3(spec);
	c = mix(base * tex * (0.55 + 0.45 * cz), c, clamp(fade, 0.0, 1.0));      // near the mouth: plain daylight
	c *= mix(1.0, 0.6, smoothstep(0.75, 1.0, abs(u)));                      // the strand's own dark edge
	float aa = fwidth(UV.x) * 1.2;
	float a = 1.0 - smoothstep(1.0 - aa, 1.0, abs(u));
	// only what he has explored, and only where no rock the plate shows stands in front
	vec3 d = wq - cave_o;
	vec3 cc = vec3(dot(d, vec3(0.70710678, 0.0, 0.70710678)), dot(d, vec3(0.70710678, 0.0, -0.70710678)), d.y);
	float rv = texture(cave_rev, (cc.xy - cave_rev_rect.xy) / cave_rev_rect.zw).r;
	a *= smoothstep(0.15, 0.5, rv * gate);
	vec2 vp = vec2(dot(cc - cave_cam, cave_R), dot(cc - cave_cam, cave_U));
	vec2 puv = vec2((vp.x - cave_win.x) / cave_win.z, (cave_win.y - vp.y) / cave_win.w);
	if (puv.x > 0.0 && puv.x < 1.0 && puv.y > 0.0 && puv.y < 1.0) {
		vec4 mk = texture(cave_mask, puv);
		vec3 e = texture(cave_dep, puv).rgb;
		float dp = cave_dep0 + (e.r * 255.0 * 256.0 + e.g * 255.0) / 65535.0 * cave_depr;
		float dc = dot(cave_cam - cc, cave_D);
		a *= 1.0 - step(0.5, mk.r) * step(0.45, mk.g) * step(dp, dc - 0.45);
	}
	ALBEDO = pow(c, vec3(2.2));
	ALPHA = a;
}
