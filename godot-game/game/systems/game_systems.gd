class_name GameSystems
extends Node
## The logic ports from the old HTML game, gathered in one node so the new game's own scripts only need two hooks:
## the HUD asks actions() for context buttons and hands unknown button ids to press(). Each sub-system is a plain
## node under this one. UI pieces (menus, cards) are the interface thread's job; these only supply data and actions.

var main: Node3D
var life: ShipLife
var clock: DayCycle
var lifeline: Lifeline


func setup(m: Node3D) -> void:
	main = m
	name = "Systems"
	clock = DayCycle.new()
	clock.name = "DayCycle"
	add_child(clock)
	clock.setup(m)
	lifeline = Lifeline.new()
	lifeline.name = "Lifeline"
	add_child(lifeline)
	lifeline.setup(m)
	SoundMix.apply()
	if m.get("t20") != null:
		life = ShipLife.new()
		life.name = "ShipLife"
		add_child(life)
		life.setup(m, m.t20)


## context buttons from every system: [[label, id, main], ...]
func actions() -> Array:
	var out := []
	if life:
		out.append_array(life.actions())
	return out


func press(id: String) -> bool:
	if life and life.press(id):
		return true
	return false
