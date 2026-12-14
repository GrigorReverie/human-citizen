class_name CaveWater
extends WaterBody
## The water of a generated cave (cavewater.py in the cave generator: pools in low rooms, flooded stretches of
## passage) as one WaterBody of the shared mechanics library, so wading, swimming, treading, rings, the wake, the
## see-through water on the body and the wet clothes all come from the same rules as the Halden pond and the rivers.
## The cave keeps its water in its baked water map (level + depth per 0.1 m cell, CavePlace.water_at); this body only
## answers for it while the captain is inside that cave. The painted surface is drawn by the cave plate itself
## (cave_plate.gdshader), which knows the rock behind the water.

var cave: CavePlace


func _init(c: CavePlace) -> void:
	cave = c
	name = "CaveWater"


func contains(x: float, z: float) -> bool:
	return cave != null and cave.inside and cave.has_water() and cave.water_at_world(x, z).y > 0.0


func depth_at(x: float, z: float) -> float:
	if cave == null or not cave.inside:
		return 0.0
	return cave.water_at_world(x, z).y


func surface_y(x: float, z: float) -> float:
	return cave.origin.y + cave.water_at_world(x, z).x


func keep_out(_x: float, _z: float, _margin := 1.0) -> bool:
	return false


func surface(_x: float, _z: float, _h: float) -> StringName:
	return &""
