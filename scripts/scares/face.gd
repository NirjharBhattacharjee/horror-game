## A pale face inside one cabinet, picked once per run, for a moment as that
## cabinet is taped shut.
extends Scare

## How close (metres, across the floor) a seal must be to the picked cabinet.
const NEAR := 0.2

@export var show_time := 0.35
## From the cabinet's base: how far out towards the player, and how high.
@export var out := 0.33
@export var up := 0.65

## Host: the picked cabinet's marker, INF before one is picked.
var cabinet := Vector3.INF

var _left := 0.0

@onready var face: Node3D = $Face


func _ready() -> void:
	face.visible = false


## Picks one `cabinet_spot` in the house (only the host's pick is used).
func place(_markers: Array[Node3D]) -> void:
	var world: Node = system._main.world if system and system._main else null
	var spots: Array[Node3D] = []
	for node: Node3D in get_tree().get_nodes_in_group(&"cabinet_spot"):
		if world and world.is_ancestor_of(node):
			spots.append(node)
	if not spots.is_empty():
		cabinet = spots[system.rng.randi_range(0, spots.size() - 1)].global_position


func wants(event: String, at: Vector3) -> bool:
	return event == "seal" and Vector2(at.x - cabinet.x, at.z - cabinet.z).length() < NEAR


func play(target: Node3D) -> void:
	var toward := Vector3.FORWARD
	if target:
		toward = target.global_position - spot
		toward.y = 0.0
		toward = toward.normalized() if toward.length() > 0.01 else Vector3.FORWARD
	face.global_position = spot + toward * out + Vector3.UP * up
	face.look_at(face.global_position + toward, Vector3.UP)
	face.visible = true
	_left = show_time
	sound(&"stinger_hit", face.global_position)


func reset() -> void:
	_left = 0.0
	face.visible = false


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		reset()
