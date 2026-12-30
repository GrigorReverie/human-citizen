// The Outrider's pieces (body, wheels, arms, ramp, turret): piece.gdshader for one vehicle made of several pictures that
// move against each other, with per-pixel depth so they sort right whatever way she faces (piece_body.gdshaderinc, RIG).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#define RIG
#include "res://pixel/piece_body.gdshaderinc"
