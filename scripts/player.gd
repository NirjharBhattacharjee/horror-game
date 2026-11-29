## First-person player: WASD to move, mouse to look, E on whatever the camera
## points at within `interact_range`. Esc frees the mouse, a click captures it.
## Carries one item at most (`held`); Q wastes it. A burn wastes it too and
## ignores all input for `burn_stun_time`.
extends CharacterBody3D

## Emitted once per burn. `cause` is `hot_oil`, `splash_occupied` or `splash_over`.
signal burned(cause: StringName)

const PITCH_LIMIT := deg_to_rad(85.0)

@export var move_speed := 3.0
@export var mouse_sensitivity := 0.003
@export var interact_range := 2.0

## The interactable under the crosshair, or null.
var focused: Interactable
## The one item in hand, or null. A carton is a basket in BAGGED.
var held: Basket
## Seconds of burn stun left. Input is ignored while it is above zero.
var stun_left := 0.0

## The interactable E was pressed on, held until E is released.
var _pressed: Interactable
var _hand := BasketView.new()

@onready var camera: Camera3D = $Camera
@onready var ray: RayCast3D = $Camera/Ray


func _ready() -> void:
	ray.target_position = Vector3(0, 0, -interact_range)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_hand.config = owner.config
	_hand.position = Vector3(0.3, -0.35, -0.6)
	camera.add_child(_hand)


## Wastes the held item, if any, and empties the hand.
func waste_held() -> void:
	if held:
		held.waste()
		held = null


## Wastes the held item, stuns the player for `burn_stun_time`, and emits `burned`.
func burn(cause: StringName) -> void:
	# Release first, so the station sees the basket before it is wasted.
	if _pressed:
		_pressed.interact_release(self)
	_pressed = null
	waste_held()
	stun_left = owner.config.burn_stun_time
	burned.emit(cause)


func _unhandled_input(event: InputEvent) -> void:
	if stun_left > 0.0:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(
			camera.rotation.x - event.relative.y * mouse_sensitivity, -PITCH_LIMIT, PITCH_LIMIT
		)
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"drop"):
		waste_held()
	elif event.is_action_pressed(&"interact") and focused:
		_pressed = focused
		_pressed.interact(self)
	elif event.is_action_released(&"interact") and _pressed:
		_pressed.interact_release(self)
		_pressed = null


func _process(delta: float) -> void:
	stun_left = maxf(stun_left - delta, 0.0)
	_hand.basket = held
	if _pressed:
		_pressed.interact_hold(self, delta)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if stun_left > 0.0:
		input = Vector2.ZERO
	var move := transform.basis * Vector3(input.x, 0, input.y) * move_speed
	velocity.x = move.x
	velocity.z = move.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - get_gravity().length() * delta
	move_and_slide()
	_update_focus()


func _update_focus() -> void:
	ray.force_raycast_update()
	var hit := ray.get_collider() as Interactable
	if hit == focused:
		return
	if focused:
		focused.set_highlighted(false)
	focused = hit
	if focused:
		focused.set_highlighted(true)
