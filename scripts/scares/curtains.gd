## The bay window's curtains. When it plays they stir with the windows shut, and
## something stands behind the left one, pressing it out.
extends Scare

@export var stir_time := 4.0
@export var sway_degrees := 4.0
## How far the shape behind presses the curtain out at most.
@export var press := 0.12

var _t := -1.0
var _behind_z := 0.0

@onready var left: Node3D = $Left
@onready var right: Node3D = $Right
@onready var behind: Node3D = $Behind


func _ready() -> void:
	_behind_z = behind.position.z
	reset()


func play(_target: Node3D) -> void:
	_t = 0.0
	behind.visible = true
	sound(&"cloth", global_position)


func reset() -> void:
	_t = -1.0
	left.rotation.x = 0.0
	right.rotation.x = 0.0
	behind.position.z = _behind_z
	behind.visible = false


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t >= stir_time:
		reset()
		return
	var swell := sin(PI * _t / stir_time)
	left.rotation.x = deg_to_rad(sway_degrees) * swell * sin(_t * 5.0)
	right.rotation.x = deg_to_rad(sway_degrees) * swell * sin(_t * 4.1 + 1.0)
	behind.position.z = _behind_z + press * swell
