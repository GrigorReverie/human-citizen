// How plants give way (12-30, Grigor: "The bushes and stuff don't move much when I walk through. Make them move more ...
// grass to be higher and also move and sway with me walking through and the winds"). One place for the bushes' pictures
// (pixel/piece_body.gdshaderinc) and the long grass (pixel/plants/grass.gdshader), so they lean together.
//   plant_field  a wrapped square of 0.5 m cells round the view (pixel/plants/plant_field.gd): RG how far a plant there is
//                pushed over (world x, z, -1..1 = PLANT_MAX), B how hard it is shaking. Everyone who walks writes it, and
//                each cell is a spring, so plants swing back and settle.
//   wind         the shared wind (pixel_common): gusts roll over the land along it, flattening grass in bands.
global uniform sampler2D plant_field : filter_linear, repeat_enable;
global uniform vec4 plant_c;          // the point the square follows (x, z), its reach (m), 1 = on

const float PLANT_MAX = 1.4;
const float PLANT_SQ = 64.0;          // metres the square is across (PlantField.N * CELL)

// xy = push (world x, z), z = shaking 0..1
vec3 plant_push(vec2 xz) {
	float d = distance(xz, plant_c.xy);
	if (plant_c.w < 0.5 || d > plant_c.z) {
		return vec3(0.0);
	}
	vec4 f = textureLod(plant_field, xz / PLANT_SQ, 0.0);
	return vec3((f.xy * 255.0 - 128.0) / 127.0 * PLANT_MAX, f.z) * (1.0 - smoothstep(plant_c.z - 5.0, plant_c.z, d));
}

// the wind's lean at a place (world x, z): a steady part, gusts ~35 m apart rolling downwind, each plant's own flutter
// (01-01, Grigor, zoomed out: "like a glitter instead of grass moving"). still 0..1: seen from so far that a blade is less
// than a dot of the picture, every plant leans alike in the gust: no flutter of its own, or single dots blink on and off
vec2 plant_wind(vec2 xz, float t, float ph, vec4 w, float still) {
	float along = dot(xz, w.xy);
	float gust = wind_gust(xz, t, w.xy);             // (shaders/tree_sway.gdshaderinc: the trees bend in the same ones)
	float lean = w.z * (0.16 + 0.62 * gust);
	float fl = sin(t * 3.7 + ph * 6.28 + along * 0.8) * (0.05 + 0.13 * w.z) * (0.5 + gust * 0.7) * (1.0 - still);
	return w.xy * (lean * (1.0 - 0.55 * still) + fl) + vec2(-w.y, w.x) * fl * 0.45;
}

// where a point u (0 root .. 1 tip) of a plant H metres tall goes when it leans by L: along the ground (x, z) and down (y)
vec3 plant_move(vec2 L, float u, float H) {
	float m = length(L);
	if (m < 0.0005) {
		return vec3(0.0);
	}
	float a = min(m, 1.35);
	float f = u * (0.3 + 0.7 * u);              // stiff at the foot, whippy at the tip
	vec2 g = L / m * sin(a) * f * H;
	return vec3(g.x, -(1.0 - cos(a)) * f * H * 0.8, g.y);
}
