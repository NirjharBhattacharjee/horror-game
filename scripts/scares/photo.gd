## The camera flash shows the Occupant at the far end of the room, facing the
## photographer. It is gone with the light.
extends Scare

@export var show_time := 0.12
## The nearest it stands, and how far when the flash meets no wall.
@export var min_distance := 2.0
@export var max_distance := 8.0
## How far in front of the wall it stands.
@export var off_wall := 0.4

var _left := 0.0

@onready var figure: Node3D = $Figure


func _ready() -> void:
	figure.visible = false


func wants(event: String, _at: Vector3) -> bool:
	return event == "photo"


func play(target: Node3D) -> void:
	if target == null or not "head" in target:
		return
	var head: Node3D = target.head
	var forward := -head.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return
	forward = forward.normalized()
	var from := head.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * max_distance)
	query.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var distance := max_distance
	if not hit.is_empty():
		distance = from.distance_to(hit.position) - off_wall
	if distance < min_distance:
		return
	var feet := target.global_position + forward * distance
	figure.global_position = feet
	figure.look_at(Vector3(from.x, feet.y, from.z), Vector3.UP)
	figure.visible = true
	_left = show_time
	sound(&"stinger_hit", feet)


func reset() -> void:
	_left = 0.0
	figure.visible = false


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		reset()
