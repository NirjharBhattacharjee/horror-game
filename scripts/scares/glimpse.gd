## The Occupant stands for a moment in a doorway of a room next to the target's,
## off to the side of where they look, at the edge of the torch. Only the target
## sees it, and it is gone when they look at it.
extends Scare

## How far from the target the doorway may be, across the floor.
@export var min_distance := 4.0
@export var max_distance := 9.0
## How far either side of the edge of the target's torch beam it stands, so it
## is lit but at the edge: nearer the look is facing it, further is in the dark.
@export var edge_degrees := 6.0
## Within this angle of the target's look it has been seen, and goes.
@export var seen_degrees := 12.0
@export var min_time := 0.4
@export var max_time := 1.2
## Where on the figure the target looks at: about its chest.
@export var chest := 1.3

var _left := 0.0
var _target: Player

@onready var figure: Node3D = $Figure


func _ready() -> void:
	figure.visible = false


## Host: a doorway of a room next to the target's that `fits` and the target can
## see, picked at random; INF when none does.
func aim(target: Node3D) -> Vector3:
	var player := target as Player
	if player == null or system == null:
		return Vector3.INF
	var graph: HouseGraph = system._graph
	var near := graph.neighbours(graph.room_at(player.global_position))
	var spots: Array[Vector3] = []
	for door: Dictionary in graph.doorways.values():
		var at: Vector3 = door.position
		var next: bool = door.rooms[0] in near or door.rooms[1] in near
		if next and fits(player, at) and _clear(player, at):
			spots.append(at)
	if spots.is_empty():
		return Vector3.INF
	return spots[system.rng.randi_range(0, spots.size() - 1)]


## Whether a figure standing at `at` is in the distance band from `player`'s head
## and within `edge_degrees` of the edge of their torch beam.
func fits(player: Player, at: Vector3) -> bool:
	var from := player.head.global_position
	var distance := Vector2(at.x - from.x, at.z - from.z).length()
	var edge := deg_to_rad(player.flashlight.spot_angle)
	var off := _off_look(player.head, at)
	return (
		distance >= min_distance
		and distance <= max_distance
		and absf(off - edge) <= deg_to_rad(edge_degrees)
	)


## Every peer: only the target's own peer shows it, at `spot`, facing them.
func play(target: Node3D) -> void:
	var player := target as Player
	if player == null or not player.is_multiplayer_authority():
		return
	_target = player
	figure.global_position = spot
	var eye := player.head.global_position
	figure.look_at(Vector3(eye.x, spot.y, eye.z), Vector3.UP)
	figure.visible = true
	_left = system.rng.randf_range(min_time, max_time) if system else max_time
	sound(&"breath", spot + Vector3.UP * chest)


func reset() -> void:
	_left = 0.0
	_target = null
	figure.visible = false


func _process(delta: float) -> void:
	if not figure.visible:
		return
	_left -= delta
	var seen := (
		is_instance_valid(_target) and _off_look(_target.head, spot) < deg_to_rad(seen_degrees)
	)
	if _left <= 0.0 or seen:
		reset()


## The angle between where `head` looks and the chest of a figure at `at`.
func _off_look(head: Node3D, at: Vector3) -> float:
	var to := at + Vector3.UP * chest - head.global_position
	return (-head.global_transform.basis.z).angle_to(to)


## Whether only players stand between the target's head and the chest at `at`.
func _clear(player: Player, at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		player.head.global_position, at + Vector3.UP * chest, 1
	)
	var players: Array[RID] = []
	for other in system.players():
		players.append(other.get_rid())
	query.exclude = players
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
