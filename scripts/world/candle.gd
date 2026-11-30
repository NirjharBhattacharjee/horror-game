## A candle spot by the fireplace, on night 3. Hold E for `candle_light_time`
## with a candle to set and light it; a lit candle is a real light. Its state
## lives in the Night system, which set `night`.
extends Interactable

const WAX_COLOR := Color(0.95, 0.92, 0.8)
const BARE_COLOR := Color(0.3, 0.3, 0.3, 0.25)

## The box a player aims at, bigger than the candle so it is easy to hit, and
## narrow enough not to cover the salt ring among the candles.
const HIT_SIZE := Vector3(0.2, 0.3, 0.2)

## Flame light, presentation only.
@export var light_energy := 1.2
@export var light_range := 4.0
@export var light_color := Color(1.0, 0.7, 0.4)

## The Night system.
var night: Node
var lit := false

var _material := StandardMaterial3D.new()
var _light := OmniLight3D.new()


func _ready() -> void:
	super()
	for shape: CollisionShape3D in find_children("*", "CollisionShape3D", false, false):
		(shape.shape as BoxShape3D).size = HIT_SIZE
		shape.position.y = HIT_SIZE.y / 2
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for child in find_children("*", "MeshInstance3D", false, false):
		(child as MeshInstance3D).material_override = _material
	_light.light_energy = light_energy
	_light.omni_range = light_range
	_light.light_color = light_color
	_light.position.y = size.y + 0.05
	add_child(_light)
	set_lit(lit)


func set_lit(on: bool) -> void:
	lit = on
	_material.albedo_color = WAX_COLOR if on else BARE_COLOR
	_light.visible = on


func hold_time() -> float:
	return night.config.candle_light_time


func can_use(player: Node) -> bool:
	return not lit and player.candles > 0 and night.unlocked("candles")


func use(player: Node) -> void:
	player.candles -= 1
	night.light_candle(self)


func prompt_text(player: Node) -> String:
	if lit:
		return "Lit"
	if not night.unlocked("candles"):
		return "A place for a candle"
	return "No candles" if player.candles <= 0 else "Hold E: set and light a candle"
