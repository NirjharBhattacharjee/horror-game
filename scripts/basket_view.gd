## Draws a basket and the fries in it: fill as height, cook as colour.
class_name BasketView
extends Node3D

const PALE := Color(0.95, 0.9, 0.6)
const GOLDEN := Color(0.9, 0.62, 0.15)
const DARK := Color(0.22, 0.12, 0.05)
const BASKET_SIZE := Vector3(0.3, 0.12, 0.25)
const FRIES_SIZE := Vector3(0.26, 0.16, 0.21)

## What to draw, or null to draw nothing.
var basket: Basket
var config: GameConfig

var _fries := MeshInstance3D.new()
var _fries_material := StandardMaterial3D.new()


## Pale to golden over the cook, golden to dark until the burn point, dark after.
static func fry_color(cook_clock: float, cfg: GameConfig) -> Color:
	if cook_clock <= cfg.cook_time:
		return PALE.lerp(GOLDEN, cook_clock / cfg.cook_time)
	var to_burn := cfg.grace_window + cfg.overcook_limit
	return GOLDEN.lerp(DARK, minf((cook_clock - cfg.cook_time) / to_burn, 1.0))


func _ready() -> void:
	var frame := MeshInstance3D.new()
	var frame_box := BoxMesh.new()
	frame_box.size = BASKET_SIZE
	frame.mesh = frame_box
	frame.position.y = BASKET_SIZE.y / 2
	add_child(frame)
	var fries_box := BoxMesh.new()
	fries_box.size = FRIES_SIZE
	fries_box.material = _fries_material
	_fries.mesh = fries_box
	add_child(_fries)


func _process(_delta: float) -> void:
	visible = basket != null
	if not basket:
		return
	_fries.visible = basket.fill > 0.0
	_fries.scale.y = maxf(basket.fill, 0.01)
	_fries.position.y = FRIES_SIZE.y * _fries.scale.y / 2
	_fries_material.albedo_color = fry_color(basket.cook_clock, config)
