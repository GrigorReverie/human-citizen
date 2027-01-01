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
uniform float flip_xz = 0.0;
uniform float bottom = 0.0;    // 1 = this card is the picture's UNDERSIDE (G = underside height / range): drawn in the BOTTOM pass only,
                               // where G > 0 (an arch's span, an awning): light passes under it. G = 0 = solid to the ground.     // a mirrored piece picture: its card mirrored across the camera's depth line (valley camera: x = -z)
global uniform vec4 hf_z;

uniform float inst = 0.0;      // 1 = cards batched in a MultiMesh (pixel_pieces 12-24): y0 = the instance's origin - 22 m
                               // (or custom .b for an underside card), range = custom .r, flip = custom .g
uniform float paged = 0.0;     // 1 = many pictures on one page (a planet's lands): which part of it rides in the instance's colour (texels)
varying flat float bends;       // a tree: its shade bends in the wind (told to shadow_mask.gdshader in the blue)
varying vec3 ci;
varying flat vec4 part;

void vertex() {
	ci = vec3(y0, range, flip_xz);
	part = COLOR;
	bends = inst > 0.5 && INSTANCE_CUSTOM.a < 0.5 ? INSTANCE_CUSTOM.b : 0.0;
	if (inst > 0.5) {
		ci = vec3(INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.b : MODEL_MATRIX[3].y - 22.0, INSTANCE_CUSTOM.r, INSTANCE_CUSTOM.g);
	}
}

vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void fragment() {
	bool up_pass = INV_VIEW_MATRIX[2].y < 0.5;
	if (up_pass != (bottom > 0.5)) {
		discard;
	}
	vec2 uv = UV;      // (the card's texels stay put in the world whichever side it is seen from)
	uv = ci.z > 0.5 ? vec2(1.0) - uv.yx : uv;
	if (paged > 0.5) {
		uv = (part.xy + clamp(uv * part.zw, vec2(0.5), part.zw - 0.5)) / vec2(textureSize(hb, 0));
	}
	vec4 t = texture(hb, uv);
	if (t.a < 0.5) {
		discard;
	}
	float h = ci.x + t.r * ci.y;
	if (bottom > 0.5) {
		if (t.g < 0.012) {
			discard;
		}
		h = ci.x + t.g * ci.y;
	}
	float v = clamp((h - hf_z.x) / (hf_z.y - hf_z.x), 0.0, 1.0) * 65535.0;
	v = max(v, 1.0);
	float hi = floor(v / 256.0);
	float lo = v - hi * 256.0;
	vec3 c = vec3(hi / 255.0, lo / 255.0, bends);
	ALBEDO = out_srgb > 0.5 ? to_lin(c) : c;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// (Metal draws these into numbers that lose nothing; the shadows are tuned to what the browser's 8 bits make of them)
	c = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
	ALBEDO = floor(max(1.055 * pow(c, vec3(0.416666667)) - 0.055, vec3(0.0)) * 255.0 + 0.49) / 255.0;      // (.49: 55.508 becomes 55 there, or a thin line of shade follows the land)
#endif
}
