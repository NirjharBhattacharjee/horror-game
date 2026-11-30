## One co-op player. The node's name is its peer id, and that peer owns it:
## only the owner reads input and moves it, and the MultiplayerSynchronizer
## sends position, look and flashlight to everyone else.
## WASD to move, mouse to look, F toggles the flashlight. Movement and look
## need the mouse captured, so an open menu freezes the player.
extends CharacterBody3D

const PITCH_LIMIT := deg_to_rad(85.0)

@export var move_speed := 3.0
@export var mouse_sensitivity := 0.003

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera
@onready var flashlight: SpotLight3D = $Head/Flashlight
@onready var body: MeshInstance3D = $Body


func _enter_tree() -> void:
	set_multiplayer_authority(str(name).to_int())


func _ready() -> void:
	var local := is_multiplayer_authority()
	camera.current = local
	# Your own capsule would block your camera; everyone else sees it.
	body.visible = not local
	set_physics_process(local)
	set_process_unhandled_input(local)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotation.x = clampf(
			head.rotation.x - event.relative.y * mouse_sensitivity, -PITCH_LIMIT, PITCH_LIMIT
		)
	elif event.is_action_pressed(&"toggle_flashlight"):
		flashlight.visible = not flashlight.visible


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var move := transform.basis * Vector3(input.x, 0, input.y) * move_speed
	velocity.x = move.x
	velocity.z = move.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - get_gravity().length() * delta
	move_and_slide()
