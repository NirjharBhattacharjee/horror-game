## A mattress dumped in the long grass, lying at its first `scare_spot`. Each
## time it plays it takes one step, but only while no player's camera faces it:
## first it stands upright, then it stands at its last marker, nearer the house.
extends Scare

const STEPS := 2
## Height of its middle when it stands on end (the kit's mattress is 1.9 m long).
const STAND := 0.95

## Within this angle of a camera's forward, the mattress counts as watched.
@export var watch_degrees := 70.0

## 0 lying far, 1 standing far, 2 standing near.
var step := 0

var _owed := 0
var _far := Vector3.ZERO
var _near := Vector3.ZERO

@onready var mattress: Node3D = $Mattress


func place(markers: Array[Node3D]) -> void:
	super(markers)
	_far = markers.front().global_position
	_near = markers.back().global_position
	_show()


func play(_target: Node3D) -> void:
	_owed = mini(_owed + 1, STEPS - step)


func reset() -> void:
	step = 0
	_owed = 0
	_show()


## Whether any player's camera faces it.
func watched() -> bool:
	if system == null:
		return false
	for player: Player in system.players():
		var to := mattress.global_position + Vector3.UP * 0.5 - player.head.global_position
		if (-player.head.global_transform.basis.z).angle_to(to) < deg_to_rad(watch_degrees):
			return true
	return false


func _process(_delta: float) -> void:
	if _owed > 0 and not watched():
		step += 1
		_owed -= 1
		_show()


func _show() -> void:
	if step == 0:
		mattress.global_transform = Transform3D(Basis(Vector3.UP, 0.4), _far)
		return
	var facing := _near - _far
	facing.y = 0.0
	facing = facing.normalized() if facing.length() > 0.01 else Vector3.FORWARD
	# On its end: the long side up, the top facing the house.
	var upright := Basis(Vector3.UP, facing, Vector3.UP.cross(facing))
	var at := _far if step == 1 else _near
	mattress.global_transform = Transform3D(upright, at + Vector3.UP * STAND)
