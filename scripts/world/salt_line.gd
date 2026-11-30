## The floor of a doorway that takes salt. Hold E for `salt_time` with a charge
## to lay a line. Its state lives in the Night system, which set `night` and `doorway`.
extends Interactable

const SALT_COLOR := Color(0.95, 0.95, 0.92)
const BARE_COLOR := Color(0.3, 0.3, 0.3, 0.25)

## The Night system.
var night: Node
## The doorway id, as HouseGraph names it.
var doorway := ""
var laid := false

var _material := StandardMaterial3D.new()


func _ready() -> void:
	super()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for child in find_children("*", "MeshInstance3D", false, false):
		(child as MeshInstance3D).material_override = _material
	set_laid(laid)


func set_laid(on: bool) -> void:
	laid = on
	_material.albedo_color = SALT_COLOR if on else BARE_COLOR


func hold_time() -> float:
	return night.config.salt_time


func can_use(player: Node) -> bool:
	return not laid and player.salt_charges > 0


func use(player: Node) -> void:
	player.salt_charges -= 1
	night.lay_salt(self)


func prompt_text(player: Node) -> String:
	if laid:
		return "Salted"
	return "Out of salt" if player.salt_charges <= 0 else "Hold E: lay salt"
