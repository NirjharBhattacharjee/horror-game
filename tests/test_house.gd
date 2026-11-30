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
		var across := Vector3(0.0, 0.0, 0.5) if _on_horizontal_wall(at) else Vector3(0.5, 0.0, 0.0)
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


## True when a room's north or south edge runs through the point.
func _on_horizontal_wall(at: Vector2) -> bool:
	for row: Array in HouseScript.ROOMS:
		var r: Rect2 = row[1]
		var on_edge := is_equal_approx(r.position.y, at.y) or is_equal_approx(r.end.y, at.y)
		if on_edge and at.x > r.position.x and at.x < r.end.x:
			return true
	return false
