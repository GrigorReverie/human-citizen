class_name CaveSite
extends RefCounted
## Which cave the rules are about (12-31). V3Cave, the dark, the falls, the squad's way-finding and the walk-in all work on
## one cave: the one he is at. Lowhollow is the first; the generated ones (blender/pixel_town/cave_plan.py makes the plan,
## cave_gen.py draws it, pixel/caves/caves.json holds both) stand in the wide land (WideLand.BUILD "cave"). Caves lie far
## apart, so whoever is near one is near only that one, and V3Cave.watch_sites() turns the rules over to it.
## A cave's own metres: x east, y north from the outer end of its cut; the land it lies under is rect, the drawn rock round
## its mouth is ledge.

const HOME := "cave"                  # Lowhollow, by its name on his map
const REACH := 160.0                  # from its middle: near enough for its rules
const OUT := Rect2(-12.0, -8.0, 25.0, 25.0)      # cave.py's OUT: the patch of land drawn round every mouth

static var id := HOME
static var at := ValleyMap.CAVE
static var rect := ValleyMap.BUTTE
static var ledge := ValleyMap.LEDGE


## where a cave would lie whose layout starts at this point
static func use(name: String, origin: Vector2, body: Array) -> void:
	id = name
	at = origin
	rect = land(origin, body)
	ledge = Rect2(origin.x + OUT.position.x, origin.y - OUT.end.y, OUT.size.x, OUT.size.y)


static func land(origin: Vector2, body: Array) -> Rect2:
	return Rect2(origin.x + float(body[0]), origin.y - float(body[3]), float(body[2]) - float(body[0]), float(body[3]) - float(body[1]))


static func home() -> void:
	id = HOME
	at = ValleyMap.CAVE
	rect = ValleyMap.BUTTE
	ledge = ValleyMap.LEDGE


## the open end of the cut, where he starts down
static func mouth() -> Vector2:
	return at + Vector2(-6.0, 1.0)
