## One co-op player. The node's name is its peer id, and that peer owns it:
## only the owner reads input and moves it, and Sync sends position, look and
## flashlight to everyone else. The host owns `state`, `salt_charges` and
## `candles`, and StateSync sends them to everyone.
## WASD to move, mouse to look, F toggles the flashlight, E uses what the
## crosshair is on (`focused`). Movement and look need the mouse captured, so an
## open menu freezes the player.
class_name Player
extends CharacterBody3D

enum State { FREE, POSSESSED, DOWN }

const PITCH_LIMIT := deg_to_rad(85.0)
## Body and head heights standing and lying down (DOWN).
const BODY_Y := 0.9
const HEAD_Y := 1.6
const LYING_Y := 0.3

@export var move_speed := 3.0
@export var mouse_sensitivity := 0.003
## How far the crosshair reaches an interactable.
@export var reach := 2.0
## What the host allows on top of `reach`: the target's size and network lag.
@export var reach_slack := 1.0
## Metres per second the body moves towards a pin while controlled.
@export var pin_speed := 2.0

## Host-owned, synced. A downed player lies on the floor.
var state := State.FREE:
	set(value):
		state = value
		if is_node_ready():
			_pose()
var salt_charges := 0
var candles := 0
## Set by Main when it spawns the player; shown above everyone else's head.
var player_name := ""
## The interactable under the crosshair within reach, or null. Owner only.
var focused: Interactable
## While true, input is ignored and the body goes where `pin_to` sends it.
var controlled := false

## The interactable E was pressed on, until E is released or focus moves.
var _pressed: Interactable
var _pin := Vector3.ZERO
var _pin_speed := 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera
@onready var ray: RayCast3D = $Head/Camera/Ray
@onready var flashlight: SpotLight3D = $Head/Flashlight
@onready var body: MeshInstance3D = $Body
@onready var hud: CanvasLayer = $Hud
@onready var prompt: Label = $Hud/Prompt
@onready var hold_bar: ProgressBar = $Hud/Hold
@onready var name_label: Label3D = $NameLabel


func _enter_tree() -> void:
	set_multiplayer_authority(peer_id())
	$StateSync.set_multiplayer_authority(1)


func _ready() -> void:
	var local := is_multiplayer_authority()
	camera.current = local
	# Your own capsule would block your camera; everyone else sees it.
	body.visible = not local
	hud.visible = local
	name_label.text = player_name
	name_label.visible = not local
	ray.target_position = Vector3(0, 0, -reach)
	ray.add_exception(self)
	ray.enabled = local
	set_physics_process(local)
	set_process(local)
	set_process_unhandled_input(local)
	_pose()


## The peer that owns this player.
func peer_id() -> int:
	return str(name).to_int()


func set_controlled(on: bool) -> void:
	controlled = on
	_pin = global_position
	_pin_speed = 0.0
	if on:
		release_interact()


## Sends a controlled body to `at`, at `speed` metres per second (0: `pin_speed`).
func pin_to(at: Vector3, speed := 0.0) -> void:
	_pin = at
	_pin_speed = speed


func press_interact() -> void:
	release_interact()
	if is_instance_valid(focused) and state == State.FREE and not controlled:
		_pressed = focused
		_pressed.interact(self)


func release_interact() -> void:
	if is_instance_valid(_pressed):
		_pressed.interact_release(self)
	_pressed = null


## Asks the host to use `target`. Called by the interactable when a use completes.
func request_use(target: Interactable) -> void:
	_request_use.rpc_id(1, get_path_to(target))


## Host only: checks peer `sender`'s request to use `target` and runs it.
## Returns why it was refused, or "" when it was used.
func handle_request(sender: int, target: Interactable) -> String:
	if sender != peer_id():
		return "not yours"
	if state != State.FREE:
		return "not free"
	if target == null:
		return "nothing there"
	var far := head.global_position.distance_to(target.global_position) > reach + reach_slack
	if far or not _can_see(target):
		return "out of reach"
	if not target.can_use(self):
		return "refused"
	target.use(self)
	return ""


## Whether only house geometry (layer 1) could block this head's view of the
## middle of `target`: players, props (Interactable.LAYER) and other players'
## Rescue handles (layer 2) are seen through.
func _can_see(target: Interactable) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		head.global_position,
		target.global_position + Vector3(0, target.size.y / 2, 0),
		1 | target.collision_layer
	)
	var skip: Array[RID] = []
	for node in get_parent().get_children():
		if node is Player:
			skip.append(node.get_rid())
	while true:
		query.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.collider == target:
			return true
		if not hit.collider is Interactable:
			return false
		skip.append(hit.rid)
	return false


@rpc("any_peer", "call_local", "reliable")
func _request_use(path: NodePath) -> void:
	if multiplayer.is_server():
		handle_request(multiplayer.get_remote_sender_id(), get_node_or_null(path) as Interactable)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion and not controlled:
		rotate_y(-event.relative.x * mouse_sensitivity * Settings.mouse_scale)
		head.rotation.x = clampf(
			head.rotation.x - event.relative.y * mouse_sensitivity * Settings.mouse_scale,
			-PITCH_LIMIT,
			PITCH_LIMIT
		)
	elif event.is_action_pressed(&"toggle_flashlight"):
		flashlight.visible = not flashlight.visible
	elif event.is_action_pressed(&"interact"):
		press_interact()
	elif event.is_action_released(&"interact"):
		release_interact()


func _process(delta: float) -> void:
	if not is_instance_valid(focused):
		focused = null
	if not is_instance_valid(_pressed):
		_pressed = null
	if _pressed and (_pressed != focused or state != State.FREE):
		release_interact()
	if _pressed:
		_pressed.interact_hold(self, delta)
	prompt.text = focused.prompt_text(self) if focused and state == State.FREE else ""
	hold_bar.visible = _pressed != null and _pressed.hold_time() > 0.0
	if hold_bar.visible:
		hold_bar.value = _pressed.hold_fraction()


func _physics_process(delta: float) -> void:
	_update_focus()
	if controlled:
		velocity = Vector3.ZERO
		var speed := _pin_speed if _pin_speed > 0.0 else pin_speed
		global_position = global_position.move_toward(_pin, speed * delta)
		return
	var input := Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var move := transform.basis * Vector3(input.x, 0, input.y) * move_speed
	velocity.x = move.x
	velocity.z = move.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - get_gravity().length() * delta
	move_and_slide()


func _pose() -> void:
	var down := state == State.DOWN
	body.rotation.x = PI / 2 if down else 0.0
	body.position.y = LYING_Y if down else BODY_Y
	head.position.y = LYING_Y if down else HEAD_Y


func _update_focus() -> void:
	ray.force_raycast_update()
	var hit := ray.get_collider() as Interactable
	if hit == focused:
		return
	if is_instance_valid(focused):
		focused.set_highlighted(false)
	focused = hit
	if focused:
		focused.set_highlighted(true)
