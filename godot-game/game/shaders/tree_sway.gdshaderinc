// Trees and the wind (01-01, Grigor: "I don't see the trees bending a little bit. It's only the grass."). One place for the
// trees' pictures (pixel/piece_body.gdshaderinc) and for the shade they throw (every reader of the still shadow picture), so
// a tree and its shadow bend together, in the same gusts as the grass (pixel/plants/plants.gdshaderinc).
//   tree_wind   xy the way it blows, z how hard (0.35 a breeze, 1.1 a storm), w the wind's own clock: it runs faster in a hard
//               wind, so gusts roll faster without a jump (valley_main._shared); z 0 = trees stand still (link treewind=0)
// Whoever takes this in has hf_mask, hf_mask_on, hf_mask_rect and sun_dir before it.
global uniform vec4 tree_wind;

// the gusts, 0 between them .. 1 in one: about 35 m apart, rolling downwind
float wind_gust(vec2 xz, float t, vec2 dir) {
	float along = dot(xz, dir);
	float over = dot(xz, vec2(-dir.y, dir.x));
	float roll = sin(along * 0.17 - t * 1.5 + 1.5 * sin(over * 0.08 + t * 0.19) + 0.7 * sin(along * 0.05 - t * 0.31));
	return smoothstep(-0.25, 1.0, roll);
}

// how far (m, world x z) a tree standing at xz is bent over, h metres up: the foot holds, the crown goes furthest
vec2 tree_sway(vec2 xz, float h) {
	float t = tree_wind.w;
	float g = wind_gust(xz, t, tree_wind.xy);
	float ph = xz.x * 0.37 + xz.y * 0.23;
	float l = tree_wind.z * (0.020 + 0.115 * g + 0.034 * (0.35 + g) * sin(t * 1.3 + ph));      // leaning, and swinging back and past
	float c = tree_wind.z * 0.022 * (0.35 + g) * sin(t * 0.9 + ph * 1.7);
	float b = h < 9.0 ? h * h / 9.0 : 9.0 + (h - 9.0) * 0.55;
	return (tree_wind.xy * l + vec2(-tree_wind.y, tree_wind.x) * c) * b;
}

// where in the still shadow picture a spot's shade is now. Under trees the picture also says how high up the tree the shade
// comes from (b, with nothing in a; shadow_mask.gdshader); the shade moves as far as the tree does up there
vec2 shade_at(vec2 at) {
	if (hf_mask_on.w < 0.5 || tree_wind.z <= 0.0) {
		return at;
	}
	vec4 from_tree = textureLod(hf_mask, vec2(hf_mask_on.w < 1.5 ? at.x * 0.5 : at.x, at.y), 0.0);
	if (from_tree.b <= from_tree.a + 0.006) {
		return at;
	}
	float h = from_tree.b * 24.0;
	vec2 stem = hf_mask_rect.xy + at * hf_mask_rect.z + sun_dir.xz / max(sun_dir.y, 0.2) * h;
	return clamp(at - tree_sway(stem, h) / hf_mask_rect.z, vec2(0.003), vec2(0.997));
}
