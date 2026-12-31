class_name V3Globe
extends RefCounted
## The planet as a globe on the wrist map: what the MAP screen shows when it is zoomed out past the flat map. Drag
## turns it, two fingers or + and - come closer, a tap sets a waypoint, and close enough it hands over to the flat map.
## Knows nothing about Tessaly: it draws whatever Planet it is given. V3Device owns the touches, the buttons, the sheet.

const NEAR := 7.0                 # closer than this the flat map is the better picture
const PIN_NAMES := 2.2            # small places get names from here on

var planet: Planet
var rect: ColorRect
var mat: ShaderMaterial
var at := Vector2.ZERO            # latitude, longitude in the middle (degrees)
var zoom := 1.0
var spin := Vector2.ZERO          # degrees a second: it runs on after a flick
var follow := true
var mr := Rect2()


func _init(p: Planet) -> void:
	planet = p
	mat = ShaderMaterial.new()
	mat.shader = load("res://pixel/ui/v3_globe.gdshader")
	mat.set_shader_parameter("cells", Vector2(PlanetRecipe.N, PlanetRecipe.M))
	rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	rect.visible = false


func show(on: bool) -> void:
	if on and mat.get_shader_parameter("globe") == null:
		mat.set_shader_parameter("globe", ImageTexture.create_from_image(planet.globe_image()))
	rect.visible = on


func radius() -> float:
	return minf(mr.size.x, mr.size.y) * 0.44 * zoom


func step(dt: float, area: Rect2, you: Vector2, px: float, held: bool) -> void:
	mr = area
	if follow:
		var to := planet.lat_lon(you.x, you.y)
		var d := Vector2(to.x - at.x, wrapf(to.y - at.y, -180.0, 180.0))
		at += d * minf(1.0, dt * 6.0) if d.length() > 0.02 else d
	elif not held:
		turn(spin * dt)
		spin *= exp(-dt * 2.4)
	at.y = wrapf(at.y, -180.0, 180.0)
	rect.position = mr.position
	rect.size = mr.size
	mat.set_shader_parameter("at", Vector2(deg_to_rad(at.x), deg_to_rad(at.y)))
	mat.set_shader_parameter("radius", radius())
	mat.set_shader_parameter("size_px", mr.size)
	mat.set_shader_parameter("px", px)


func turn(d: Vector2) -> void:
	at.x = clampf(at.x + d.x, -80.0, 80.0)
	at.y = wrapf(at.y + d.y, -180.0, 180.0)


## a finger moved by d (game px) in dt seconds
func drag(d: Vector2, dt: float) -> void:
	follow = false
	var k := rad_to_deg(1.0 / maxf(radius(), 1.0))
	var g := Vector2(d.y * k, -d.x * k / maxf(cos(deg_to_rad(at.x)), 0.35))
	turn(g)
	spin = spin.lerp(g / maxf(dt, 0.008), 0.4).limit_length(240.0)


## where a latitude, longitude lies on the sheet, or null when it is round the back
func on_sheet(ll: Vector2):
	var la := deg_to_rad(ll.x)
	var lo := deg_to_rad(ll.y - at.y)
	var l0 := deg_to_rad(at.x)
	var z := sin(l0) * sin(la) + cos(l0) * cos(la) * cos(lo)
	if z < 0.05:
		return null
	var q := Vector2(cos(la) * sin(lo), -(cos(l0) * sin(la) - sin(l0) * cos(la) * cos(lo)))
	var p := mr.get_center() + q * radius()
	return p if mr.grow(-V3Style.pt(4)).has_point(p) else null


## the latitude, longitude under a spot of the sheet, or null beside the ball
func under(p: Vector2):
	var q := (p - mr.get_center()) / radius()
	q.y = -q.y
	var r2 := q.length_squared()
	if r2 >= 1.0:
		return null
	var z := sqrt(1.0 - r2)
	var l0 := deg_to_rad(at.x)
	return Vector2(rad_to_deg(asin(clampf(z * sin(l0) + q.y * cos(l0), -1.0, 1.0))),
			wrapf(at.y + rad_to_deg(atan2(q.x, z * cos(l0) - q.y * sin(l0))), -180.0, 180.0))


## kilometres between two places, straight over the ball
static func km(a: Vector2, b: Vector2) -> float:
	var x := sin(deg_to_rad(a.x)) * sin(deg_to_rad(b.x)) + cos(deg_to_rad(a.x)) * cos(deg_to_rad(b.x)) * cos(deg_to_rad(b.y - a.y))
	return acos(clampf(x, -1.0, 1.0)) / TAU * Planet.ROUND / 1000.0


## the name of the land at a latitude, longitude ("Open sea" over deep water)
func land_name(ll: Vector2) -> String:
	var h := planet.here_of(ll)
	var g := planet.ground(h.x, h.y)
	return "Open sea" if g.w > 0.0 and g.x <= PlanetRecipe.SEA_Y else String(planet.land_at(h.x, h.y)["name"])
