// Pixel pivot: a flat ship picture's real outline in the global height buffer (render layer 2). The ship was baked
// once from straight above (tools/bake_ship_sprite.gd: R = top height / range); this one horizontal card writes those
// heights in the TOP pass, so the parked Brask (or the wreck) casts its true shape at any sun angle for one draw.
// The BOTTOM pass (camera looking up) skips it: the land under the ship is its lowest layer.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D hb : filter_nearest, repeat_disable;
uniform float y0 = 0.0;
uniform float range = 24.0;
uniform float out_srgb = 0.0;
uniform float flip_xz = 0.0;     // a mirrored piece picture: its card mirrored across the camera's depth line (valley camera: x = -z)
global uniform vec4 hf_z;

vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void fragment() {
	if (INV_VIEW_MATRIX[2].y < 0.5) {
		discard;
	}
	vec4 t = texture(hb, flip_xz > 0.5 ? vec2(1.0) - UV.yx : UV);
	if (t.a < 0.5) {
		discard;
	}
	float h = y0 + t.r * range;
	float v = clamp((h - hf_z.x) / (hf_z.y - hf_z.x), 0.0, 1.0) * 65535.0;
	v = max(v, 1.0);
	float hi = floor(v / 256.0);
	float lo = v - hi * 256.0;
	vec3 c = vec3(hi / 255.0, lo / 255.0, 0.0);
	ALBEDO = out_srgb > 0.5 ? to_lin(c) : c;
}
