## The hot-water tank in the storage room: knock on it with E.
extends Interactable

@export var radius := 0.25


func _ready() -> void:
	super()
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = size.y
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.56, 0.55)
	material.metallic = 0.5
	material.roughness = 0.5
	tube.material = material
	(get_child(0) as MeshInstance3D).mesh = tube  # Interactable's box, added first


func use(_player: Node) -> void:
	get_parent().knocked()


func prompt_text(_player: Node) -> String:
	return "E: knock on the tank"
