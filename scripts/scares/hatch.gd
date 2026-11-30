## The fireplace hatch stands open. It slams shut when someone comes near.
extends Scare

## Degrees the door swings out from the fireplace.
@export var open_degrees := -110.0
## How close a player gets before it shuts.
@export var near := 2.0

var opened := false
## Held open by the night 3 hatch: no scare plays and it never shuts by itself.
var held := false

@onready var hinge: Node3D = $Hinge


## Also hides the house's own hatch (its collision and node stay), so only this
## door is drawn.
func place(markers: Array[Node3D]) -> void:
	super(markers)
	var world: Node = system._main.world if system and system._main else null
	var living: Node = world.find_child("Living", true, false) if world else null
	var house_hatch: Node = living.get_node_or_null("Fireplace/Hatch") if living else null
	if house_hatch:
		for mesh: Node in house_hatch.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).visible = false


func play(_target: Node3D) -> void:
	if held:
		return
	opened = true
	hinge.rotation.y = deg_to_rad(open_degrees)


func reset() -> void:
	opened = false
	hinge.rotation.y = deg_to_rad(open_degrees) if held else 0.0


## Opened by the rite on night 3: stays open until `hold_open(false)`.
func hold_open(on: bool) -> void:
	held = on
	reset()


func _process(_delta: float) -> void:
	if not opened or system == null:
		return
	for player: Node3D in system.players():
		if player.global_position.distance_to(global_position) < near:
			reset()
			sound(&"hatch", global_position)
			return
