## Draws one portion: a basket frame (or a carton once scooped, or nothing on
## the tray), the fries in it with fill as height and cook as colour, and a
## white layer once salted.
class_name BasketView
extends Node3D

const PALE := Color(0.95, 0.9, 0.6)
const GOLDEN := Color(0.9, 0.62, 0.15)
const DARK := Color(0.22, 0.12, 0.05)
const BASKET_SIZE := Vector3(0.3, 0.12, 0.25)
const FRIES_SIZE := Vector3(0.26, 0.16, 0.21)
const CARTON_SIZE := Vector3(0.15, 0.1, 0.12)
const CARTON_COLOR := Color(0.75, 0.78, 0.82)
## How narrow the fries are in a carton, as a share of their basket width.
const CARTON_FRIES_WIDTH := 0.5

## What to draw, or null to draw nothing.
var basket: Basket
var config: GameConfig

var _frame := _box(BASKET_SIZE, Color.GRAY)
var _carton := _box(CARTON_SIZE, CARTON_COLOR)
var _fries := _box(FRIES_SIZE, PALE)
var _salt := _box(Vector3(FRIES_SIZE.x, 0.01, FRIES_SIZE.z), Color.WHITE)


## Pale to golden over the cook, golden to dark until the burn point, dark after.
static func fry_color(cook_clock: float, cfg: GameConfig) -> Color:
	if cook_clock <= cfg.cook_time:
		return PALE.lerp(GOLDEN, cook_clock / cfg.cook_time)
	var to_burn := cfg.burn_time() - cfg.cook_time
	return GOLDEN.lerp(DARK, minf((cook_clock - cfg.cook_time) / to_burn, 1.0))


static func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = StandardMaterial3D.new()
	mesh.material.albedo_color = color
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position.y = size.y / 2
	return instance


func _ready() -> void:
	for part in [_frame, _carton, _fries, _salt]:
		add_child(part)


func _process(_delta: float) -> void:
	visible = basket != null
	if not basket:
		return
	var in_carton := basket.state in [Basket.State.BAGGED, Basket.State.DELIVERED]
	_frame.visible = basket.state != Basket.State.IN_TRAY and not in_carton
	_carton.visible = in_carton
	_fries.visible = basket.fill > 0.0
	var width := CARTON_FRIES_WIDTH if in_carton else 1.0
	_fries.scale = Vector3(width, maxf(basket.fill, 0.01), width)
	_fries.position.y = FRIES_SIZE.y * _fries.scale.y / 2
	_fries.mesh.material.albedo_color = fry_color(basket.cook_clock, config)
	_salt.visible = basket.salted and _fries.visible
	_salt.scale = Vector3(width, 1.0, width)
	_salt.position.y = FRIES_SIZE.y * _fries.scale.y
