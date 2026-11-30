extends TestCase

const HOUSE := preload("res://scenes/house.tscn")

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


func test_front_door_is_walkable() -> void:
	var house := HOUSE.instantiate()
	tree.root.add_child(house)
	await tree.physics_frame
	await tree.physics_frame
	var space := (house as Node3D).get_world_3d().direct_space_state
	# From the front yard, through the front door, into the living room.
	var walk := PhysicsRayQueryParameters3D.create(Vector3(6.2, 1.0, -2.0), Vector3(6.2, 1.0, 3.4))
	check(space.intersect_ray(walk).is_empty(), "front door and entrance doorway are open")
	# Room 1's south wall below the bay window is solid.
	var wall := PhysicsRayQueryParameters3D.create(Vector3(2.0, 0.4, -2.0), Vector3(2.0, 0.4, 2.0))
	check(not space.intersect_ray(wall).is_empty(), "wall under the bay window is solid")
	house.free()
