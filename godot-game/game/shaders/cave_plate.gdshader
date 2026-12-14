// The generated cave as one painted plate (cave generator round 2, 2026-12-14).
// The plate was rendered in Blender from the game's own fixed view (orthographic, 35 degrees down) with the rock
// above the walk line cut away (camera-ray rule), then painted. This quad faces the camera over the plate's
// window; each pixel writes the plate's baked depth, so the captain, prints and dust sort against the cave walls,
// pillars and boulders. Lit by the helmet lamp (baked normals + a shadow march through the walk heights) on a
// faint cave ambient; the rock opens as far as the captain has walked (reveal map), and only inside the cave rock.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_always, blend_mix, shadows_disabled, fog_disabled;

uniform sampler2D t_flat : source_color, filter_linear, repeat_disable;
uniform sampler2D t_nrm : filter_linear, repeat_disable;
uniform sampler2D t_dep : filter_nearest, repeat_disable;
uniform sampler2D t_mask : filter_linear, repeat_disable;
uniform sampler2D t_shade : filter_linear, repeat_disable;
uniform sampler2D t_rev : filter_linear, repeat_disable;
uniform vec4 win;            // plate window in plate metres: x0, y0 (top edge), width, height
uniform vec4 walk_rect;      // walk map in cave metres: x0, y0, width, height
uniform vec4 rev_rect;       // reveal map in cave metres
uniform vec3 cam_c;          // the Blender camera position (cave coordinates)
uniform vec3 R_c;            // plate right, up, toward-camera (cave coordinates)
uniform vec3 U_c;
uniform vec3 D_c;
uniform vec3 D_w;            // toward-camera in the world
uniform float dep0 = 150.0;
uniform float depr = 300.0;
uniform vec2 d_tex = vec2(0.000625, 0.0011);
uniform float gate = 0.0;    // the plate opens as he steps into the mouth
uniform float fade = 0.0;    // daylight gone
uniform float lip_y = 0.0;   // cave y of the rock face: nothing of the plate shows in front of it
uniform vec3 lamp_p;         // cave coordinates
uniform vec3 lamp_d = vec3(0.0, 1.0, 0.0);
uniform float lamp_k = 0.0;
uniform float bright = 1.0;  // test: lift the whole cave

varying vec3 wq;

void vertex() {
	wq = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float dep(vec2 uv) {
	vec3 c = texture(t_dep, uv).rgb;
	return dep0 + (c.r * 255.0 * 256.0 + c.g * 255.0) / 65535.0 * depr;
}

// decoded, then blended: smooth positions for the lamp
float dep_b(vec2 uv) {
	vec2 f = uv / d_tex - 0.5;
	vec2 i = floor(f);
	vec2 w = f - i;
	vec2 b = (i + 0.5) * d_tex;
	return mix(mix(dep(b), dep(b + vec2(d_tex.x, 0.0)), w.x), mix(dep(b + vec2(0.0, d_tex.y)), dep(b + d_tex), w.x), w.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 vp = vec2(win.x + uv.x * win.z, win.y - uv.y * win.w);
	vec4 mk = texture(t_mask, uv);
	float d_c = dep(uv);
	vec3 P = cam_c + R_c * vp.x + U_c * vp.y - D_c * dep_b(uv);
	float rev = texture(t_rev, (P.xy - rev_rect.xy) / rev_rect.zw).r;
	float inside = smoothstep(lip_y - 0.6, lip_y + 0.4, P.y);
	float k = clamp(mk.r * rev * gate * inside, 0.0, 1.0);
	if (k < 0.01) {
		discard;
	}
	vec3 dark = vec3(0.043, 0.035, 0.031);
	// the helmet lamp on the cut-open cave (same numbers as the approved walk-in page)
	vec3 N = normalize(texture(t_nrm, uv).xyz * 2.0 - 1.0);
	vec3 L = lamp_p - P;
	float dist = length(L);
	vec3 l = L / max(dist, 0.001);
	float cone = smoothstep(0.70, 0.92, dot(-l, lamp_d));
	float att = 1.0 / (1.0 + dist * dist / 30.0) * smoothstep(17.0, 5.0, dist);
	float ndl = max(dot(N, l), 0.0);
	float vis = 1.0;
	vec2 a = lamp_p.xy;
	vec2 b = P.xy;
	float len = length(b - a);
	float skip = mix(0.55, 1.5, 1.0 - abs(N.z));      // a wall point never shadows itself
	for (int i = 1; i < 20; i++) {
		float t = float(i) / 20.0;
		if (t * len > len - skip) {
			break;
		}
		vec2 q = mix(a, b, t);
		vec4 w = texture(t_shade, (q - walk_rect.xy) / walk_rect.zw);
		float h = (w.r * 255.0 * 256.0 + w.g * 255.0) / 65535.0 * 64.0 - 40.0;
		float z = mix(lamp_p.z, P.z, t);
		float occ = max(smoothstep(z + 0.04, z + 0.5, h), smoothstep(0.5, 0.8, w.b));
		vis = min(vis, 1.0 - occ);
	}
	float flick = 0.97 + 0.03 * sin(TIME * 23.0) * sin(TIME * 7.3);
	float lamp = (cone * 0.85 + 0.15) * att * (0.3 + 0.7 * ndl) * vis * lamp_k * flick;
	// the lamp's spill round his own feet: the ground he stands on always reads (Pip: never lose the captain)
	vec2 fe = vec2(lamp_p.x, lamp_p.y) - lamp_d.xy * 0.3;
	float near_k = smoothstep(3.2, 0.4, length(P.xy - fe)) * smoothstep(1.6, 0.0, abs(P.z - (lamp_p.z - 1.3))) * lamp_k;
	lamp = max(lamp, near_k * 0.42 * vis + near_k * 0.12);
	// the page did its light in display colours: do the same, then hand Godot linear
	vec3 fl = pow(texture(t_flat, uv).rgb, vec3(1.0 / 2.2));
	vec3 day = fl * 0.92;
	vec3 lit = fl * vec3(1.0, 0.9, 0.74) * lamp * 1.75;
	lit = lit / (1.0 + max(max(lit.r, lit.g), lit.b) * 0.35);        // soft roll-off: no burnt orange
	vec3 c = mix(day, dark + fl * vec3(0.2, 0.205, 0.235) * bright, fade * 0.92 + 0.08) + lit;
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2));
	ALPHA = k;
	// floors and walls behind the walk line keep their depth; rock above the walk line is always cut in depth
	vec3 Pw = wq + D_w * (300.0 - (mk.g > 0.45 ? d_c : 449.0));
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(Pw, 1.0);
	float z_ndc = clip.z / clip.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	DEPTH = z_ndc * 0.5 + 0.5;
#else
	DEPTH = z_ndc;
#endif
}
