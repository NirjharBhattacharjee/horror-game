## A false alarm: something heavy runs across the roof over the target.
extends Scare

## Height above the target's feet: over the ceiling.
@export var roof_height := 3.0
## How far the run crosses, centred over the target.
@export var run_length := 4.0
@export var steps := 3
@export var step_time := 0.35

var _from := Vector3.ZERO
var _dir := Vector3.RIGHT
var _left := 0
var _wait := 0.0


func play(target: Node3D) -> void:
	if target == null:
		return
	_dir = target.global_transform.basis.x
	_from = target.global_position + Vector3.UP * roof_height - _dir * run_length / 2.0
	_left = steps
	_wait = 0.0


func reset() -> void:
	_left = 0


func _process(delta: float) -> void:
	if _left <= 0:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var along := float(steps - _left) / maxi(steps - 1, 1)
	sound(&"possum", _from + _dir * run_length * along)
	_left -= 1
	_wait = step_time
