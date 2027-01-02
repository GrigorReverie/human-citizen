// One piece of the live body (people/body/README.md), drawn four times from one skinning: its colour, its slope and
// height, where on the body it is, and its true shadow on the ground. Each goes into its own quarter of one small picture, in the very form the drawn
// sheets have (people/captain/*_c, _n, _p), so shaders/sprite.gdshader lights, wets, muddies and wounds him as before.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform int cell = 0;              // 0 colour, 1 slope + height, 2 body part, 3 what he throws on the ground
uniform vec4 su = vec4(1.0, 0.0, 0.0, 0.0);   // cell 3: across the shadow (xyz), 1 / half the picture (w)
uniform vec3 so = vec3(0.0);                    // ... from the ground under his hips when he lies
uniform vec4 sv = vec4(0.0, 0.8, 0.0, 0.0);   // ... and along it (xyz), where the middle lies (w)
uniform int hide = 0;              // bit per body part: covered by something worn over it
uniform float hide_top = 9.0;      // ... up to this height on him (the neck stays)
uniform vec4 tint = vec4(0.0);     // recolour: rgb (display space), a = how much
uniform vec2 wipe = vec2(-1.0, 0.0);   // quick change: x = height on him the change has reached (-1 = off), y = 1 coming on, 0 going off
uniform vec2 breath = vec2(0.0);   // chest out (m), belly out (m)

varying vec3 body;                 // cos, sin round him, height / 1.95
varying flat int pc;
varying vec3 vn;
varying float up_m;
varying vec2 ndc;
varying vec4 paint;

// (OpenGL writes an unshaded colour as it is, the app's renderer turns it from linear first)
vec3 lin(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#endif
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	paint = CUSTOM0;
	body = CUSTOM1.rgb;
	pc = int(round(CUSTOM1.a * 255.0));
	float z = body.b * 1.95;
	VERTEX += NORMAL * (breath.x * smoothstep(0.16, 0.0, abs(z - 1.33)) + breath.y * smoothstep(0.12, 0.0, abs(z - 1.10))) * step(2.0, float(pc / 16)) * step(float(pc / 16), 3.0);
	vn = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	up_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	vec4 p = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (cell == 3) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - so;
		p = vec4(dot(w, su.xyz) * su.w, (dot(w, sv.xyz) - sv.w) * su.w * sign(PROJECTION_MATRIX[1][1]), 0.5, 1.0);
	}
	ndc = p.xy;
	p.xy = p.xy * 0.5 + vec2(cell == 1 || cell == 3 ? 0.5 : -0.5, (cell >= 2 ? -0.5 : 0.5) * sign(PROJECTION_MATRIX[1][1]));       // (a small picture is drawn upside down in OpenGL)
	POSITION = p;
}

void fragment() {
	int part = pc / 16;
	if (abs(ndc.x) > 1.0 || abs(ndc.y) > 1.0 || ((hide >> part) & 1) == 1 && body.b * 1.95 < hide_top) {
		discard;
	}
	if (wipe.x >= 0.0 && (body.b * 1.95 + 0.03 * sin(atan(body.g - 0.5, body.r - 0.5) * 5.0) > wipe.x) == (wipe.y > 0.5)) {
		discard;
	}
	vec3 n = normalize(vn);
	n *= sign(n.z + 1e-5);
	if (cell == 0) {
		vec3 c = paint.rgb;
		float l = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, tint.rgb * clamp(l / 0.30, 0.35, 1.7), tint.a);
		// the hollows go deeper and a little cooler, as in the drawn sheets
		float a = mix(0.50, 1.06, smoothstep(0.05, 0.85, paint.a));
		c *= mix(vec3(0.86, 0.84, 1.0), vec3(1.0), a) * a;
		ALBEDO = lin(clamp(c, 0.0, 1.0));
	} else if (cell == 1) {
		ALBEDO = lin(vec3(n.xy * 0.5 + 0.5, clamp((up_m + 0.5) / 3.0, 0.0, 1.0)));
	} else if (cell == 3) {
		ALBEDO = vec3(0.0);
	} else {
		ALBEDO = lin(vec3(fract(atan(body.g - 0.5, body.r - 0.5) / 6.2831853), body.b, float(pc) / 255.0));
	}
}
