// Pixel pivot: one flat library piece (plant, tree, rock, prop, landmark) drawn many times by a MultiMesh.
// The picture faces the fixed camera, its ground anchor on the ground point, and is lit live from its normal + height
// map with the game's own sun, height-buffer shadows, the 4 moving lamps and the glow lamps. Swaying pieces bend
// with the shared wind and away from people and the ship's downwash; the bend grows with height up the picture.
// Instance transform: origin = ground point, basis x = width (m), y = picture height (m, along the camera's up),
// z = flip (-1 mirrors). INSTANCE_CUSTOM = atlas rect (u0, v0, du, dv). COLOR: r sway, g phase, b anchor height (0..1
// of the picture), a real height / 64 m.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_prepass_alpha;
#include "res://pixel/piece_body.gdshaderinc"
