// Cockpit glass: dark-cool tint with a soft sky reflection band, see-through.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

#include "res://shaders/light_common.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.24, 0.32, 0.36, 1.0);
uniform float broken = 0.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 n = normalize(wn);
	if (dot(n, v) < 0.0) {
		n = -n;
	}
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.0);
	float d = wp.x * 0.55 + wp.y * 1.0 - wp.z * 0.25;
	float band = smoothstep(0.93, 1.0, sin(d * 0.8 + 1.7));
	vec3 sky = sky_color.rgb * 1.3;
	ALBEDO = mix(tint.rgb, sky, clamp(fres * 0.7 + band * 0.6, 0.0, 1.0));
	ALPHA = 0.55 + 0.3 * fres;
}
