// The Outrider's model lit like the pixel pictures round her (piece_body.gdshaderinc, RIG): same sun, sky, lamps and grading.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 78;      // where she is seen her faint outline (solid_ghost) stays away
#include "res://pixel/rover/solid_rig.gdshaderinc"

uniform float night = 0.0;
uniform float gain = 1.0;
uniform float lit = 1.0;
uniform float mover = 1.0;            // (handed to every picture of hers)
uniform float in_room = 0.0;
uniform float lamp_k = 1.0;
uniform float paint_on = 0.0;
uniform vec3 paint_main = vec3(1.0);
uniform vec3 paint_acc = vec3(1.0);
uniform vec4 hull_x;                 // her body now: middle (x y z) for the shade it throws on what hangs under it
uniform mat3 hull_b;                 // ... and its axes

varying vec4 tint;                   // colour, a = open to the sky
varying vec3 nrm;
varying vec3 wpos;
varying vec3 own;                    // the point on its own part
varying vec2 kind;                   // x class (0 plain 1 panel 2 detail 3 lamp 4 glass), y 1 = hangs under the body

void vertex() {
	int code = int(CUSTOM0.r * 255.0 + 0.5);      // part + 33 x class
	int i = code % 33;
	own = VERTEX;
	wpos = part_at(i, VERTEX);
	nrm = normalize(part_dir(i, NORMAL));
	tint = COLOR;
	kind = vec2(float(code / 33), (i >= 6 && i < 24) || i >= 27 ? 1.0 : 0.0);
	POSITION = rig_clip(wpos, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE, 0.7);
	if (in_room < 0.5 && wi_t.x > 0.5 && rig_at.x > wi_box.x && rig_at.x < wi_box.z && rig_at.z > wi_box.y && rig_at.z < wi_box.w) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);      // over a room that is being looked into (no discard: the phone then draws only what is seen)
	}
}

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 n = normalize(nrm);
	vec3 see = normalize(INV_VIEW_MATRIX[2].xyz);
	float open = tint.a;
	if (dot(n, see) < -0.02) {             // the inside of a plate: through the open ramp, under the wheel arches
		n = -n;
		open *= 0.62;
	}
	int cls = int(kind.x + 0.5);
	vec3 c = tint.rgb;
	if (cls == 1) {
		// worn paint: rubbed spots and faint streaks that stay where they are on her
		float w = h31(floor(own * 11.0) + 7.0);
		c *= 0.955 + 0.07 * h31(floor(vec3(own.x * 5.0, 3.0, own.z * 5.0)));
		c = mix(c, vec3(0.52, 0.40, 0.31), step(0.965, w) * 0.45);
		c = mix(c, c * 1.03 * paint_main, paint_on);
	} else if (cls == 2) {
		c = mix(c, max(c.r, max(c.g, c.b)) * paint_acc, paint_on);
	} else if (cls == 4) {
		if (fract((own.x + own.y * 1.3 + own.z) * 0.9) > 0.72) {      // the sky in the glass
			c = pow(pow(c, vec3(2.2)) + vec3(0.05, 0.09, 0.11), vec3(1.0 / 2.2));
		}
	}
	vec3 albedo = min(c * open * gain, vec3(1.0));
	vec3 o = albedo;
	if (lit > 0.5) {
		// the shade of trees, rocks and houses comes over her as she drives in: read a little above her roof, over this very point
		vec3 sp = vec3(wpos.x, rig_at.y + 2.9, wpos.z);
		vec2 suv = (sp.xz - hf_rect.xy) / hf_rect.z;
		float occ = ss_shadow(sp, vec3(0.0, 1.0, 0.0));
		if (hf_mode > 0.5 && suv.x > 0.01 && suv.y > 0.01 && suv.x < 0.99 && suv.y < 0.99) {
			occ = max(occ, hf_march_hard(sp, vec3(0.0, 1.0, 0.0)));
		}
		if (kind.y > 0.5) {
			// her own body shades her wheels and arms: does the way to the sun pass through its box?
			vec3 p = (wpos - hull_x.xyz) * hull_b;
			vec3 L = sun_dir * hull_b;
			vec3 h = vec3(3.5, 0.72, 1.5);
			vec3 inv = 1.0 / (L + vec3(0.0001));
			vec3 a = (-h - p) * inv;
			vec3 b = (h - p) * inv;
			float t0 = max(max(min(a.x, b.x), min(a.y, b.y)), min(a.z, b.z));
			float t1 = min(min(max(a.x, b.x), max(a.y, b.y)), max(a.z, b.z));
			occ = max(occ, step(max(t0, 0.02), t1));
		}
		float vis = (1.0 - occ) * cloud_shade(rig_at.xz);
		float under_roof = clamp(in_room - 1.0, 0.0, 1.0) * wi_t.x;
		vis *= 1.0 - under_roof;
		vec3 lamps = lamp_light(wpos, n) + glow_light(wpos, n, TIME);
		lamps = lamps / (1.0 + 0.6 * max(max(lamps.r, lamps.g), lamps.b));
		o = paint_light(albedo, n, vis) * cave_dim() + albedo * lamps;
		float low = 1.0 - smoothstep(0.0, 5.0, wpos.y - rig_at.y);
		float sun_up = clamp(sun_dir.y * 1.4, 0.0, 1.0);
		o += albedo * sun_color.rgb * vec3(0.26, 0.208, 0.151) * (1.0 - max(n.y, 0.0)) * (0.35 + 0.65 * low) * sun_up * cave_dim();
		o += albedo * vec3(0.80, 0.74, 0.64) * 0.62 * (0.55 + 0.45 * max(n.y, 0.0)) * under_roof;
		o += px_rim(albedo, n, see, vis) * cave_dim() * open;
	}
	if (cls == 3) {
		o = mix(o, tint.rgb * (1.1 + 0.5 * night), max(0.45 * lamp_k, smoothstep(0.15, 0.6, night) * lamp_k));
	}
	o *= 1.0 - 0.94 * wi_t.y;
	o *= 1.0 - 0.88 * clamp(wi_t.w - 1.0, 0.0, 1.0);
	float far = clamp((-(VIEW_MATRIX * vec4(wpos, 1.0)).z - 40.0) / 900.0, 0.0, 1.0);
	ALBEDO = px_grade(o, far);
}
