## The fireplace hatch stands open. It slams shut when someone comes near.
extends Scare

## Degrees the door swings out from the fireplace.
@export var open_degrees := -110.0
## How close a player gets before it shuts.
@export var near := 2.0

var opened := false

@onready var hinge: Node3D = $Hinge


func play(_target: Node3D) -> void:
	opened = true
	hinge.rotation.y = deg_to_rad(open_degrees)


func reset() -> void:
	opened = false
	hinge.rotation.y = 0.0


func _process(_delta: float) -> void:
	if not opened or system == null:
		return
	for player: Node3D in system.players():
		if player.global_position.distance_to(global_position) < near:
			reset()
			sound(&"hatch", global_position)
			return
