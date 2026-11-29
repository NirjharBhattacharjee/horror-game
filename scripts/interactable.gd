## Something the player can look at and press E on. Builds its own grey box
## (mesh and collision) of `size`, standing on the node's origin.
## Stations extend this; until they do, it is a plain "E: use <label>" box.
class_name Interactable
extends StaticBody3D

## The hook a scare script listens to. Nothing in v0.1 scares with it.
signal event(name: StringName, data: Dictionary)

const HIGHLIGHT_COLOR := Color(1.0, 0.85, 0.2, 0.35)

@export var label := ""
@export var size := Vector3(1.0, 0.9, 0.8)

var highlighted := false

var _mesh := MeshInstance3D.new()


func _ready() -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	_mesh.position.y = size.y / 2
	add_child(_mesh)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position.y = size.y / 2
	add_child(shape)


func prompt_text(_player: Node) -> String:
	return "E: use %s" % label


func interact(_player: Node) -> void:
	event.emit(&"used", {})


func interact_hold(_player: Node, _delta: float) -> void:
	pass


func interact_release(_player: Node) -> void:
	pass


func set_highlighted(on: bool) -> void:
	highlighted = on
	if on:
		var overlay := StandardMaterial3D.new()
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		overlay.albedo_color = HIGHLIGHT_COLOR
		_mesh.material_overlay = overlay
	else:
		_mesh.material_overlay = null
