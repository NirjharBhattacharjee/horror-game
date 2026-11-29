## Something the player can look at and press E on. Builds its own grey box
## (mesh and collision) of `size`, standing on the node's origin.
## Stations extend this; until they do, it is a plain "E: use <label>" box.
## A subclass that overrides `_ready` must call `super()`.
class_name Interactable
extends StaticBody3D

## The hook a scare script listens to. Nothing in v0.1 scares with it.
signal event(name: StringName, data: Dictionary)

const HIGHLIGHT_COLOR := Color(1.0, 0.85, 0.2, 0.35)

static var _highlight: StandardMaterial3D

@export var label := ""
@export var size := Vector3(1.0, 0.9, 0.8)

var highlighted := false

var _mesh: MeshInstance3D


func _ready() -> void:
	if not _highlight:
		_highlight = StandardMaterial3D.new()
		_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight.albedo_color = HIGHLIGHT_COLOR
	_mesh = MeshInstance3D.new()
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
	_mesh.material_overlay = _highlight if on else null
