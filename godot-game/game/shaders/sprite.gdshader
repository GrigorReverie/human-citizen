// A person drawn from pre-rendered sprites (8 directions, colour + normal/height atlases), shown on a
// quad that faces the fixed camera, exactly as it was rendered (35 degrees down). Lit live with the same
// painted light and height-buffer shadows as the world.
// Clothing states (round 8): a third atlas (prt, half size) gives each pixel a spot on his body: R = angle round the
// trunk or limb (stored + 0.5, so 0.5 = front, 0.75 = his right; seam at his back), G = height on him standing (0..1.95 m), B = part * 16 + class.
// The coat map (CaptainCoat) holds wet / mud / dust / snow per body spot in five lanes (trunk, left leg,
// right leg, left arm, right arm), so a wet line or a muddy knee stays put on the clothes as he moves.
// Injuries are per part: bandage, splint, torn cloth, blood, round the wound centre ctr[part].
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;   // fog off: distance fog washed him out far more than the ground under him
#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/snow_path.gdshaderinc"

uniform sampler2D col : source_color, filter_linear, repeat_disable;
uniform sampler2D nrm : filter_linear, repeat_disable;
uniform sampler2D prt : filter_nearest, repeat_disable;
uniform sampler2D prt_lin : filter_linear, repeat_disable;   // the same picture, smooth body coordinates (half size)
uniform sampler2D coat : filter_linear, repeat_enable;
uniform float has_prt = 0.0;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);   // uv rectangle of the current frame
uniform vec3 foot = vec3(0.0);                   // world position of the feet
uniform float indoor = 0.0;                      // 1 inside the ship (the picture's own baked light)
uniform float sink = 0.0;                        // metres of leg hidden (deep snow, mud, water)
uniform float push = 0.7;                        // metres towards the camera, so the ground never cuts the feet
uniform vec4 inj[16];                            // per part: bandage, splint, torn, blood (0..1)
uniform vec4 ctr[16];                            // per part: wound angle (0..1), height (m), size (m), 0
uniform float snow_top = 0.0;                    // fresh snow settled on top of him
uniform float grime = 0.0;                       // all-over dirt
uniform vec3 mud_col = vec3(0.073, 0.033, 0.016);   // linear colours from here on
uniform vec3 dust_col = vec3(0.39, 0.23, 0.13);
// townsfolk (V3): the captain's body worn by someone else. Each colour is linear; its alpha is how much it replaces the
// painting (0 = keep his). Classes: 1 skin, 2 hair + beard, 4 jacket, 5 trousers, 6 boots, 7 harness + belts, 9 gloves.
uniform vec4 look_skin = vec4(0.0);
uniform vec4 look_hair = vec4(0.0);
uniform vec4 look_jacket = vec4(0.0);
uniform vec4 look_pants = vec4(0.0);
uniform vec4 look_harness = vec4(0.0);
// everyone but the captain (V3Surface, 12-29): wet from the boots up to soak.x metres (soak.y = how wet), muddy up to
// soak.z (soak.w = how much), rained on from the head down. By height, so it fits any sheet, robes and suits included
uniform vec4 soak = vec4(0.0);
uniform float rained = 0.0;

// standing in deep snow (V3, 12-31): x = metres of snow round him, y = how far his soles are below its top, z = half the
// width he digs. What the near edge of his way covers is not drawn, pixel by pixel: no straight line across his legs
uniform vec3 snow_in = vec3(0.0);
uniform vec2 snow_line = vec2(0.0);              // caked on everyone but the captain: up to x m, how thick
varying vec3 at_w;
// a live body (people/body): its slope and part pictures lie beside the colour in one picture (xy, zw = how far), and the
// drawn line round him and where one thing lies over another is laid here, one art pixel wide
uniform vec4 cells = vec4(0.0);
uniform float lines = 0.0;

const int LANE[16] = int[](0, 0, 0, 0, 3, 4, 3, 4, 3, 4, 1, 2, 1, 2, 1, 2);
// how bright each kind of surface is in the painting, so a tint keeps the painted shading and lines
const float REF[10] = float[](0.02, 0.07, 0.03, 0.02, 0.09, 0.07, 0.04, 0.04, 0.026, 0.09);   // linear
// the captain's average brightness per class, display space (townsfolk recolour)
const float LREF[10] = float[](0.2, 0.35, 0.22, 0.2, 0.294, 0.265, 0.24, 0.239, 0.22, 0.29);
// how much water darkens it (skin and leather the least)
const float SOAK[10] = float[](0.0, 0.12, 0.45, 0.42, 0.30, 0.40, 0.22, 0.25, 0.10, 0.30);

void vertex() {
	vec3 to_cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	at_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += (vec4(to_cam * push, 0.0) * MODEL_MATRIX).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

// lay a colour over the painting but keep its light and dark (folds, lines)
vec3 tint(vec3 base, vec3 over, float k, float ref) {
	float sh = clamp(lum(base) / ref, 0.18, 1.45);
	return mix(base, over * sh, clamp(k, 0.0, 1.0));
}

void fragment() {
	vec2 uv = frame.xy + UV * frame.zw;
	vec4 c = texture(col, uv);
	if (c.a < 0.5) {
		discard;
	}
#ifdef PLAIN                            // (pixel/app_start.gd)
	ALBEDO = c.rgb * 0.8;
#else
	vec3 t = texture(nrm, uv + cells.xy).rgb;
	vec2 nxy = t.xy * 2.0 - 1.0;
	float nz = sqrt(max(0.0, 1.0 - dot(nxy, nxy)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nxy, nz, 0.0)).xyz);
	float h = clamp(-0.5 + t.b * 3.0, 0.0, 2.0);
	if (sink > 0.001 && -0.5 + t.b * 3.0 < sink) {
		discard;
	}
	if (snow_in.y > 0.02) {
		float hh = -0.5 + t.b * 3.0;
		if (hh < snow_in.y) {
			vec3 bk = normalize(INV_VIEW_MATRIX[2].xyz);
			vec3 rt = normalize(INV_VIEW_MATRIX[0].xyz);
			vec2 p0 = foot.xz + rt.xz * dot(at_w - foot, rt);
			float below = snow_in.y - hh;
			for (int i = 1; i <= 10; i++) {
				float up = below * (float(i) - 0.5) / 10.0;
				if (below - up > snow_cut(p0 + bk.xz / bk.y * up, snow_in.x, vec3(foot.xz, snow_in.z)) + 0.03) {
					discard;
				}
			}
		}
	}
	vec3 base = c.rgb;
	float wet = 0.0;
	if (has_prt > 0.5) {
		vec3 p = texture(prt, uv + cells.zw).rgb;
		vec2 pl = texture(prt_lin, uv + cells.zw).rg;
		int b = int(round(p.b * 255.0));
		int pid = b / 16;
		int cls = b - pid * 16;
		if (pid > 0 && pid < 16 && cls > 0 && cls < 10) {
			// angle is stored with its seam at his back; smooth between pixels except across that seam
			float un = p.r * 255.0 / 256.0;
			float ul = pl.r * 255.0 / 256.0;
			float u = fract((abs(ul - un) < 0.25 ? ul : un) + 0.5);
			float z = (abs(pl.g - p.g) < 0.08 ? pl.g : p.g) * 1.95;
			int lane = LANE[pid];
			vec4 m = texture(coat, vec2(u, (float(lane) * 96.0 + clamp(z / 1.95 * 96.0, 0.5, 95.5)) / 480.0));
			vec2 bc = vec2(u * 64.0, z * 40.0);               // body coordinates for patterns: they stick to the clothes
			float n1 = vnoise(bc * 0.5);
			float n2 = vnoise(bc * 1.7 + 7.0);
			float ref = REF[cls];
			bool cloth = cls >= 3 && cls != 6 && cls != 9;
			wet = m.r;
			// townsfolk recolour: the pipeline shows colours as written (display space), so keep the painted light and dark
			// against the captain's own average brightness of that class (LREF, measured on his idle sheet)
			vec4 lk = cls == 1 ? look_skin : cls == 2 ? look_hair : cls == 4 ? look_jacket : cls == 5 ? look_pants : (cls == 7 || cls == 9) ? look_harness : vec4(0.0);
			if (lk.a > 0.0) {
				base = mix(base, lk.rgb * clamp(lum(base) / LREF[cls], 0.3, 1.8), lk.a);
			}
			// grime: an all-over film of dust, worst low down
			base = tint(base, dust_col, grime * (0.12 + 0.2 * (1.0 - smoothstep(0.2, 1.2, z))) * (0.7 + 0.6 * n1), ref);
			// dust: dry, pale, patchy
			float dk = smoothstep(0.08, 0.7, m.b + (n2 - 0.5) * 0.35) * 0.6;
			base = tint(base, dust_col * 1.08, dk, ref);
			// water: darker, deeper colour, a tide line on cloth where it stops
			float wk = smoothstep(0.15, 0.55, wet + (n1 - 0.5) * 0.18);
			base = mix(base, base * (1.0 - SOAK[cls]) * vec3(0.96, 0.98, 1.04), wk);
			// mud: blotchy, wet mud dark and glossy, dry mud pale and cracked
			float mk = smoothstep(0.22, 0.62, m.g + (n1 - 0.5) * 0.45 + (n2 - 0.5) * 0.2);
			vec3 mc = mud_col * mix(2.2, 1.15, wet) * (0.8 + 0.4 * n2);
			base = tint(base, mc, mk * 0.92, ref);
			// snow caked on: clumps, white-blue
			float sk = smoothstep(0.25, 0.6, m.a + (n2 - 0.5) * 0.5);
			base = mix(base, vec3(0.79, 0.87, 1.0) * (0.85 + 0.15 * n1), sk * 0.9);
			// fresh snow settled on top (shoulders, head, arms): where the surface faces up
			float up = smoothstep(0.35, 0.8, n.y) * smoothstep(0.35, 0.6, snow_top + (n2 - 0.5) * 0.4);
			base = mix(base, vec3(0.85, 0.91, 1.0), up * 0.95);
			// injuries on this part
			vec4 v = inj[pid];
			vec4 w = ctr[pid];
			if (dot(v, vec4(1.0)) > 0.001) {
				float circ = pid <= 3 ? 0.95 : (pid <= 9 ? 0.30 : 0.42);
				float du = (fract(u - w.x + 0.5) - 0.5) * circ;       // metres round the body from the wound
				float dz = z - w.y;                                  // metres up from the wound
				float sz = w.z;
				// torn cloth: a ragged hole showing skin, dark frayed edge
				if (v.z > 0.01 && cloth) {
					float r = length(vec2(du * 1.4, dz)) / (sz * (0.55 + 0.35 * v.z));
					float rag = r + (vnoise(bc * 2.6) - 0.5) * 0.55;
					base = mix(base, base * 0.35, smoothstep(1.15, 0.95, rag) * v.z);
					base = mix(base, vec3(0.34, 0.155, 0.089), smoothstep(0.88, 0.7, rag) * v.z);
				}
				// blood: soaks out from the wound and runs down
				if (v.w > 0.01) {
					float down = dz < 0.0 ? dz * (0.35 + 0.25 * vnoise(vec2(u * 90.0, 0.0))) : dz;
					float r = length(vec2(du, down)) / (sz * (0.6 + 1.0 * v.w));
					float bk = smoothstep(1.05, 0.65, r + (n2 - 0.5) * 0.45) * smoothstep(0.0, 0.25, v.w);
					base = tint(base, vec3(0.26, 0.006, 0.004) * mix(1.0, 0.65, v.w), bk * 0.95, ref);
					wet = max(wet, bk * 0.8);
				}
				// bandage: a wrap round the limb (or torso) over the wound
				if (v.x > 0.5) {
					float half_h = sz * 0.75;
					if (abs(dz) < half_h) {
						float wrap = fract((dz + u * 0.05) * 22.0);
						vec3 bandc = vec3(0.79, 0.73, 0.59) * (0.86 + 0.14 * smoothstep(0.0, 0.2, wrap) * smoothstep(1.0, 0.8, wrap));
						bandc = mix(bandc, vec3(0.45, 0.033, 0.024), v.w * 0.55 * smoothstep(0.7, 0.2, length(vec2(du, dz)) / sz));
						float sh = clamp(lum(c.rgb) / ref, 0.6, 1.2);
						base = bandc * sh;
						wet = wet * 0.5;
					}
				}
				// splint: two stiff boards along the sides of the limb, strapped
				if (v.y > 0.5 && pid > 3) {
					float side = min(abs(fract(u - 0.25 + 0.5) - 0.5), abs(fract(u - 0.75 + 0.5) - 0.5));
					if (side < 0.055 && abs(dz) < sz * 2.4) {
						base = vec3(0.147, 0.107, 0.064) * clamp(lum(c.rgb) / ref, 0.5, 1.2);
					}
					if (abs(abs(dz) - sz * 1.6) < 0.018 || abs(dz) < 0.015) {
						base = vec3(0.073, 0.06, 0.047) * clamp(lum(c.rgb) / ref, 0.5, 1.2);
					}
				}
			}
		}
	}
	if (soak.y + soak.w + rained > 0.01) {
		vec2 hc = vec2(UV.x * frame.z * float(textureSize(col, 0).x), h * 60.0);
		float e1 = vnoise(hc * 0.22);
		float e2 = vnoise(hc * 0.55 + 9.0);
		// water: darker and a little cooler up to a line that is ragged like cloth drinking it
		float wk = soak.y * (1.0 - step(soak.x + (e1 - 0.5) * 0.07, h));
		wk = max(wk, smoothstep(0.0, 1.0, rained * 2.2 - (1.0 - clamp(h / 1.7, 0.0, 1.0)) * 1.2 + (e1 - 0.5) * 0.3));
		base = mix(base, base * vec3(0.60, 0.63, 0.68), wk);
		wet = max(wet, wk);
		// mud: a solid coat on the boots, breaking into spatter towards its top
		float mh = h / max(soak.z, 0.01);
		float mk = step(0.25 + 0.75 * mh, soak.w * 1.25 + (e2 - 0.5) * 0.7) * step(h, soak.z + 0.05) * step(0.02, soak.w);
		base = mix(base, mud_col * mix(2.4, 1.5, wk) * (0.8 + 0.4 * e1), mk);
	}
	if (snow_line.y > 0.02) {
		vec2 hs = vec2(UV.x * frame.z * float(textureSize(col, 0).x), h * 60.0);
		float sk = step(h + (vnoise(hs * 0.22) - 0.5) * 0.10, snow_line.x) * step(0.45 + 0.4 * h / max(snow_line.x, 0.01), snow_line.y + (vnoise(hs * 0.5 + 4.0) - 0.5) * 0.8);
		base = mix(base, vec3(0.79, 0.87, 1.0) * (0.85 + 0.15 * vnoise(hs * 0.3)), sk * 0.9);
	}
	vec3 wp = foot + vec3(0.0, h, 0.0);
	if (lines > 0.0) {
		vec2 px = 1.0 / vec2(textureSize(col, 0));
		float edge = 0.0;
		float inner = 0.0;
		int me = int(round(texture(prt, uv + cells.zw).b * 255.0));
		for (int i = 0; i < 4; i++) {
			vec2 d = px * (i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(-1.0, 0.0) : i == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0));
			if (texture(col, uv + d).a < 0.5) {
				edge = max(edge, i == 3 ? 0.35 : 1.0);         // (the top edge catches the light)
			} else {
				// who lies behind? seen from above at a fixed slant, a row higher means so much higher or so much further back
				float rise = (texture(nrm, uv + cells.xy + d).b - t.b) * 3.0;
				float flat_on = float(i == 2 ? -1 : i == 3 ? 1 : 0) * lines;
				inner = max(inner, smoothstep(0.07, 0.13, rise * -1.0 - 0.0 + flat_on) * (i < 2 ? 0.8 : 0.0));
				int it = int(round(texture(prt, uv + cells.zw + d).b * 255.0));
				if (it % 16 != me % 16 && i != 3) {
					inner = max(inner, 0.45);
				}
			}
		}
		base *= mix(vec3(1.0), vec3(0.42, 0.38, 0.46), max(edge * 0.75, inner * 0.55));
	}
	vec3 lit = base;
	if (indoor < 0.5) {
		float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
		lit = paint_light(base, n, vis) * 1.12 * cave_dim() + base * lamp_light(wp, n);
		lit += px_rim(base, n, INV_VIEW_MATRIX[2].xyz, vis) * cave_dim();
		lit += base * vec3(0.15, 0.16, 0.21) * wi_t.y * (1.0 - 0.8 * wi_t.z);         // in the cave: the same faint cool fill as the rock (less in the deep parts)
		// a lit building room: the same ceiling-panel light as its walls and floor (pixel/piece_body.gdshaderinc)
		if (wi_t.x > 0.0 && wi_t.y < 0.5 && foot.x > wi_box.x && foot.x < wi_box.z && foot.z > wi_box.y && foot.z < wi_box.w) {
			lit += base * vec3(0.80, 0.74, 0.64) * 0.62 * (0.6 + 0.4 * max(n.y, 0.0) + 0.25 * nz) * wi_t.x;
		}
		// warm ground bounce on the lower body and the shadow side
		lit += base * bounce_color.rgb * 0.30 * (1.0 - smoothstep(0.0, 1.4, h)) * clamp(sun_dir.y * 1.4, 0.0, 1.0) * (1.0 - max(n.y, 0.0)) * cave_dim();
		// wet cloth and skin catch a little sheen from the sun
		float ndl = max(0.0, dot(n, sun_dir));
		lit += vec3(0.06) * wet * pow(ndl, 6.0) * vis;
	} else {
		lit = base * vec3(1.0, 0.96, 0.9) * (0.98 + 0.2 * n.y + 0.1 * nz);
	}
	ALBEDO = lit;
#endif
}
