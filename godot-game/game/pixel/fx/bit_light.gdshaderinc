// The light on a bit of something small in the air: a grain of dust, a crumb, a blade, a drop (01-01, Grigor: "If the
// [dust] that lifts from the foot print is in the shade, it should be darker too so it doesn't look like it is glowing").
// The ground's own shade falls on it, whoever or whatever throws it, a cloud's too, and at night the lamps near it.
// After light_common and pixel_common. c = its colour, p = its middle (m).
vec3 bit_light(vec3 c, vec3 p, vec2 frag) {
	float open = px_sun(p + vec3(0.0, 0.10, 0.0), vec3(0.0, 1.0, 0.0), frag) * cloud_shade(p.xz);
	float high = smoothstep(-0.05, 0.2, sun_dir.y);
	vec3 o = c * mix(shade_color.rgb * 0.3 + sky_color.rgb * 0.5, sun_color.rgb * 0.88 + sky_color.rgb * 0.22, high);
	// (the same cool layer the ground gets in a cast shadow: paint_light_dir)
	o *= mix(mix(CAST_SHADOW, vec3(0.36, 0.43, 0.72), clamp(sun_dir.y * 4.0, 0.0, 1.0)), vec3(1.0), open);
	vec3 lit = lamp_light(p, vec3(0.0, 1.0, 0.0)) + glow_light(p, vec3(0.0, 1.0, 0.0), TIME);
	o += c * lit / (1.0 + 0.6 * max(max(lit.r, lit.g), lit.b)) * 0.8;
	float l = dot(o, vec3(0.3, 0.59, 0.11));
	return o * mix(1.0, l * (3.0 - 2.0 * clamp(l, 0.0, 1.0)), 0.45);
}
