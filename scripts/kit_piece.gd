## A mesh copied from one piece of the Blender kit (assets/models/kit.glb), by name.
extends MeshInstance3D

const KIT := preload("res://assets/models/kit.glb")

## piece name -> its mesh, so the kit is opened once per piece.
static var _meshes := {}

@export var piece := ""


func _ready() -> void:
	if not _meshes.has(piece):
		var kit := KIT.instantiate()
		var source := kit.get_node_or_null(piece) as MeshInstance3D
		_meshes[piece] = source.mesh if source else null
		kit.free()
	mesh = _meshes[piece]
