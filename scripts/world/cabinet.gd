## A cabinet to tape shut. Hold E for `seal_time` to seal it. Its state lives in
## the Night system, which spawned it and set `night`.
extends Interactable

const TAPE_COLOR := Color(0.85, 0.8, 0.55)

## The Night system.
var night: Node
var sealed := false

var _tape: MeshInstance3D


func _ready() -> void:
	super()
	_tape = MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(size.x + 0.02, 0.08, size.z + 0.02)
	_tape.mesh = strip
	_tape.position.y = size.y / 2
	var material := StandardMaterial3D.new()
	material.albedo_color = TAPE_COLOR
	_tape.material_override = material
	add_child(_tape)
	set_sealed(sealed)


## Where the house's kit draws this cabinet: its own box is not drawn, but its
## collision, tape and highlight stay.
func hide_box() -> void:
	var box := get_child(0) as MeshInstance3D  # Interactable's box, added first
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color.TRANSPARENT
	box.material_override = clear
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_sealed(on: bool) -> void:
	sealed = on
	if _tape:
		_tape.visible = on


func hold_time() -> float:
	return night.config.seal_time


func can_use(_player: Node) -> bool:
	return not sealed


func use(_player: Node) -> void:
	night.seal(self)


func prompt_text(_player: Node) -> String:
	return "Sealed" if sealed else "Hold E: seal the cabinet"
