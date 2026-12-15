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
uniform sampler2D t_ink : filter_linear, repeat_disable;   // r ink distance (texels / 4), g pale rim, b contact shadow, a open rock (smoothed cut)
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
uniform float feet_z = 0.0;  // the captain's floor height (cave z): lower ground sinks into the dark, higher reads nearer
// cave water (cavewater.py): water.png per walk cell, R G = surface level (like walk.png, reaching a little past the
// shore), B = depth * 50 over the bed; rings and the wake come from the shared Fx (CavePlace copies its uniforms)
uniform bool water_on = false;
uniform sampler2D t_water : filter_nearest, repeat_disable;
uniform vec3 cave_o;          // the cave frame's origin in the world (for the Fx rings, which live in world x, z)
#include "res://fx/shaders/fx_water.gdshaderinc"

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
	vec4 ik = texture(t_ink, uv);
	// walls reach their cut top (outlined, pale rim); floors keep their own edge fade
	float km = max(mk.r, ik.a);
	if (water_on) {     // the water surface covers its basin even where the cut map left the deep bed open
		vec4 wt0 = texture(t_water, (P.xy - walk_rect.xy) / walk_rect.zw);
		float lev0 = (wt0.r * 255.0 * 256.0 + wt0.g * 255.0) / 65535.0 * 64.0 - 40.0;
		if (lev0 > -38.0 && lev0 > P.z) {
			km = 1.0;
		}
	}
	float k = clamp(km * rev * gate * inside, 0.0, 1.0);
	if (k < 0.01) {
		discard;
	}
	vec3 dark = vec3(0.043, 0.035, 0.031);
	// the helmet lamp on the cut-open cave (same numbers as the approved walk-in page)
	vec3 N = normalize(texture(t_nrm, uv).xyz * 2.0 - 1.0);
	// (Grigor 07:29Z 12-14: high ledges lit wrong) the baked normals are blurred, so a ledge top leaned toward the lamp
	// and glowed. Tops are flat: the lamp only grazes a top near his eye height and never lights one above it.
	N = normalize(mix(N, vec3(0.0, 0.0, 1.0), smoothstep(0.55, 0.8, N.z)));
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
	float top_k = smoothstep(0.6, 0.85, N.z);
	float over = mix(1.0, smoothstep(lamp_p.z + 0.05, lamp_p.z - 0.45, P.z), top_k);   // a top above the lamp: unlit
	float lamp = (cone * 0.85 + 0.15) * att * mix(0.3 + 0.7 * ndl, ndl, top_k) * vis * over * lamp_k * flick;
	// the page did its light in display colours: do the same, then hand Godot linear
	vec3 fl = pow(texture(t_flat, uv).rgb, vec3(1.0 / 2.2));
	vec3 day = fl * 0.92;
	vec3 lit = fl * vec3(1.0, 0.9, 0.74) * lamp * 1.75;
	lit = lit / (1.0 + max(max(lit.r, lit.g), lit.b) * 0.35);        // soft roll-off: no burnt orange
	// cave readability round (Grigor 06:13Z 12-14: edges, up/down, under, walls vs unexplored):
	// explored rock keeps a dim cool memory tone (never the black of unexplored), contact shadows under ledges,
	// wall feet and low roofs, lower ground sinks away, higher ground reads nearer
	float below = smoothstep(0.3, 4.5, feet_z - P.z);
	float above = smoothstep(0.4, 2.5, P.z - feet_z);
	float ao = ik.b;
	vec3 amb = fl * vec3(0.46, 0.46, 0.53) * (1.0 - 0.72 * ao) * (1.0 - 0.6 * below) * (1.0 + 0.15 * above) * bright;
	lit *= (1.0 - 0.45 * ao * top_k);                                // walls facing him keep the lamp; tops keep contact shadow
	vec3 c = mix(day, dark + amb, fade * 0.92 + 0.08) + lit;
	// pale lit rim on every lip and cut wall top (brighter in the lamp), thin warm ink on every edge
	float mouth = smoothstep(lip_y + 0.8, lip_y + 3.5, P.y);         // the approved mouth keeps its own painted look
	float rimk = ik.g * (0.55 + 0.45 * fade) * (1.0 - 0.5 * below) * mouth;
	c += rimk * vec3(0.30, 0.27, 0.22) * (0.55 + 1.4 * min(lamp, 1.0));
	// ink is a distance field (texels to the nearest line): the same thin line at any zoom
	float ppt = d_tex.x / max(fwidth(uv.x), 1e-6);                  // screen pixels per ink texel
	float dpx = ik.r * 4.0 * ppt;                                    // screen pixels to the line
	float hw = clamp(0.22 * ppt, 0.45, 1.8);                          // half width ~0.9 cm, about a pixel at least
	float ln = 1.0 - smoothstep(hw - 0.6, hw + 0.6, dpx);
	c = mix(c, vec3(0.13, 0.085, 0.065), ln * (0.4 + 0.5 * fade) * mouth);
	// ---- cave water (Grigor 2026-12-14): still, clear and dark. The rock under it shows through, warm light dying
	// first, so deep water goes green-black; his lamp glints on the surface; rings and the wake from the shared Fx.
	// A ray that reaches rock below the surface went through the water first: Q is where it met the surface.
	if (water_on) {
		vec4 wt = texture(t_water, (P.xy - walk_rect.xy) / walk_rect.zw);
		float lev = (wt.r * 255.0 * 256.0 + wt.g * 255.0) / 65535.0 * 64.0 - 40.0;
		if (lev > -38.0) {
			float th = lev - P.z;
			if (th > 0.0) {
				float path = th / max(D_c.z, 0.2);
				vec3 Q = P + D_c * path;
				vec2 qw = cave_o.xz + vec2(0.70710678, 0.70710678) * Q.x + vec2(0.70710678, -0.70710678) * Q.y;
				vec3 Lq = lamp_p - Q;
				float dq = length(Lq);
				vec3 lq = Lq / max(dq, 0.001);
				float att_q = 1.0 / (1.0 + dq * dq / 30.0) * smoothstep(17.0, 5.0, dq) * lamp_k;
				float cone_q = smoothstep(0.62, 0.92, dot(-lq, lamp_d));
				vec3 trans = exp(-path * vec3(1.05, 0.55, 0.42));
				vec3 haze = vec3(0.07, 0.10, 0.105) * (0.7 + 0.3 * fade) + vec3(0.10, 0.17, 0.16) * att_q * (0.25 + 0.75 * cone_q);
				c = c * trans + haze * (1.0 - trans);
				// a faint gloss of the dark roof, a glint of the lamp (ripples break it up)
				vec2 nn = vec2(fx_vnoise(qw * 3.1 + vec2(TIME * 0.11, 0.0)) - 0.5, fx_vnoise(qw * 2.7 + vec2(0.0, TIME * 0.09) + 7.3) - 0.5);
				vec3 sn = normalize(vec3(nn * 0.09, 1.0));
				vec3 hh = normalize(lq + D_c);
				float glint = pow(max(dot(sn, hh), 0.0), 90.0) * att_q * 2.2;
				c = mix(c, vec3(0.13, 0.15, 0.16), 0.22 * smoothstep(0.0, 0.3, th));            // the surface catches the dim cave above it
				c += vec3(1.0, 0.9, 0.74) * glint;
				vec2 wl = fx_water_lines(qw);
				c += wl.x * vec3(0.42, 0.46, 0.46) * (0.18 + 1.1 * att_q * (0.3 + 0.7 * cone_q)) * smoothstep(0.0, 0.06, th);
				c *= 1.0 - 0.3 * wl.y * smoothstep(0.0, 0.06, th);
				// the shore: a thin pale wet line where the water meets the rock
				float shore = 1.0 - smoothstep(0.0, 0.035, th);
				c = mix(c, vec3(0.50, 0.48, 0.42) * (0.35 + 0.9 * att_q), shore * 0.45 * mouth);
			}
		}
	}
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
