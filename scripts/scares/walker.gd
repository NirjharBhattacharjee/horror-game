## A tall figure walks past the corridor windows, from its first `scare_spot` to
## its last, and is gone.
extends Scare

@export var walk_speed := 1.1

var _from := Vector3.ZERO
var _to := Vector3.ZERO

@onready var figure: Node3D = $Figure


func _ready() -> void:
	figure.visible = false


func place(markers: Array[Node3D]) -> void:
	super(markers)
	_from = markers.front().global_position
	_to = markers.back().global_position


func play(_target: Node3D) -> void:
	figure.global_position = _from
	if not _from.is_equal_approx(_to):
		figure.look_at(_to, Vector3.UP)
	figure.visible = true
	sound(&"creak", _from)


func reset() -> void:
	figure.visible = false


func _process(delta: float) -> void:
	if not figure.visible:
		return
	figure.global_position = figure.global_position.move_toward(_to, walk_speed * delta)
	if figure.global_position.is_equal_approx(_to):
		reset()
