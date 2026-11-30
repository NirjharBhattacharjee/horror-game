extends TestCase

const HOUSE := preload("res://scenes/house.tscn")
const HouseScript := preload("res://scripts/house.gd")

const AREAS: Array[StringName] = [
	&"Entrance",
	&"Room1",
	&"Living",
	&"Room2",
	&"Dining",
	&"Bathroom",
	&"Nook",
	&"Corridor",
	&"Kitchen",
	&"Room3",
	&"Storage",
	&"Backyard",
	&"FrontYard",
	&"SidePath",
	&"Shed",
]


func test_house_has_every_area_and_spawns() -> void:
	var house := HOUSE.instantiate()
	tree.root.add_child(house)
	await tree.process_frame
	check_eq(house.name, &"House", "root name")
	for area in AREAS:
		check(house.get_node_or_null(NodePath(area)) != null, "%s exists" % area)
	check(house.get_node_or_null("Living/Fireplace/Hatch") != null, "fireplace hatch")
	var spawns := tree.get_nodes_in_group("spawn").filter(
		func(n: Node) -> bool: return house.is_ancestor_of(n) and n is Marker3D
	)
	check(spawns.size() >= 4, "at least 4 spawns, got %d" % spawns.size())
	house.free()


func test_every_door_is_walkable_and_windows_are_closed() -> void:
	var house: Node3D = HOUSE.instantiate()
	tree.root.add_child(house)
	await tree.physics_frame
	await tree.physics_frame
	var space := house.get_world_3d().direct_space_state
	var doors := 0
	for o: Array in HouseScript.OPENINGS:
		var at: Vector2 = o[0]
		var y: float = 1.0 if o[2] == 0.0 else (o[2] + o[3]) / 2.0
		var across := (
			Vector3(0.0, 0.0, 0.5) if HouseScript.on_horizontal_wall(at) else Vector3(0.5, 0.0, 0.0)
		)
		var centre := Vector3(at.x, y, at.y)
		var hit := space.intersect_ray(
			PhysicsRayQueryParameters3D.create(centre - across, centre + across)
		)
		if o[2] == 0.0:
			doors += 1
			check(hit.is_empty(), "door at %s is open" % at)
		else:
			check(not hit.is_empty(), "window at %s has a pane" % at)
	check_eq(doors, 13, "door count")
	# From the front yard, through the front door, into the living room.
	var walk := PhysicsRayQueryParameters3D.create(Vector3(6.2, 1.0, -2.0), Vector3(6.2, 1.0, 3.4))
	check(space.intersect_ray(walk).is_empty(), "front door and entrance doorway line up")
	house.free()


func test_art_pass_is_dark_and_dressed() -> void:
	var house: Node3D = HOUSE.instantiate()
	tree.root.add_child(house)
	await tree.process_frame
	var fireplace := house.get_node("Living/Fireplace")
	check(not (fireplace.get_child(0) as MeshInstance3D).visible, "grey fireplace hidden")
	check(fireplace.get_node_or_null("Fireplace") is MeshInstance3D, "kit fireplace in its place")
	check(house.get_node("Living/Fireplace/Hatch").get_node_or_null("Hatch") != null, "kit hatch")
	check_eq(_meshes(house, "KitchenRun"), 1, "kitchen run")
	check_eq(_meshes(house, "CeilingRose*"), 4, "four roses")
	check_eq(_meshes(house, "DoorFrame*"), 11, "door frames, none in the shed or storeroom")
	check_eq(_meshes(house, "Window*"), 3, "window frames")
	var lights := house.find_children("*", "Light3D", true, false)
	check_eq(lights.size(), 1, "only the moon lights the house")
	var moon := lights[0] as DirectionalLight3D
	check(moon != null and moon.shadow_enabled, "moonlight casts shadows")
	var floor_mesh := house.get_node("Room2").get_child(0).get_child(0) as MeshInstance3D
	var floor_mat := floor_mesh.material_override as StandardMaterial3D
	check(floor_mat.albedo_texture != null, "the stained carpet is textured")
	house.free()


func _meshes(house: Node, pattern: String) -> int:
	return house.find_children(pattern, "MeshInstance3D", true, false).size()
