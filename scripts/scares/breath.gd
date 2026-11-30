## Someone breathes out, close behind a lone player.
extends Scare

## How far behind the target's head.
@export var behind := 0.5
@export var head_height := 1.6


func play(target: Node3D) -> void:
	if target == null:
		return
	# A body faces -z, so +z is behind it.
	var back := target.global_transform.basis.z
	sound(&"breath", target.global_position + back * behind + Vector3.UP * head_height)
