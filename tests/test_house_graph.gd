extends TestCase

const HOUSE := preload("res://scenes/house.tscn")

## The diagram in docs/plan.md, except room2's door, which the house has on dining.
const EDGES := [
	["entrance", "front_yard"],
	["entrance", "room1"],
	["entrance", "living"],
	["dining", "room2"],
	["dining", "living"],
	["dining", "nook"],
	["bathroom", "nook"],
	["corridor", "dining"],
	["corridor", "kitchen"],
	["corridor", "room3"],
	["backyard", "corridor"],
	["backyard", "shed"],
	["backyard", "storage"],
	["backyard", "side_path"],
	["front_yard", "side_path"],
]

## Where each scare's markers go.
const SCARE_ROOMS := {
	"walker": "corridor",
	"hatch": "living",
	"mattress": "backyard",
	"hands": "storage",
	"shadow": "room2",
	"curtains": "room1",
	"knocking": "storage",
}


func _house() -> Node3D:
	var house: Node3D = HOUSE.instantiate()
	tree.root.add_child(house)
	return house


func _markers(house: Node, group: String) -> Array:
	return house.find_children("*", "Marker3D", true, false).filter(
		func(n: Node) -> bool: return n.is_in_group(group)
	)


func test_rooms_and_edges_match_the_plan() -> void:
	var house := _house()
	var graph := HouseGraph.from_scene(house)
	var want := {}
	for edge: Array in EDGES:
		want[edge[0]] = want.get(edge[0], []) + [edge[1]]
		want[edge[1]] = want.get(edge[1], []) + [edge[0]]
	var rooms := graph.rooms()
	rooms.sort()
	var want_rooms := want.keys()
	want_rooms.sort()
	check_eq(rooms, want_rooms, "room ids")
	for room: String in want:
		var n: Array = want[room]
		n.sort()
		check_eq(graph.neighbours(room), n, "%s neighbours" % room)
	check_eq(graph.doorways.size(), 15, "doorway count")
	var salted := graph.doorways.keys().filter(
		func(id: String) -> bool: return graph.doorways[id].salt
	)
	check_eq(salted.size(), 9, "salt doorways")
	check_eq(graph.doorway_between("kitchen", "corridor"), "corridor|kitchen", "doorway id")
	check_eq(graph.doorway_between("kitchen", "living"), "", "no doorway")
	for area: Area3D in house.find_children("RoomArea", "Area3D", true, false):
		var shape: CollisionShape3D = area.get_child(0)
		check_eq(graph.room_at(shape.global_position), area.get_meta("room_id"), "area centre")
	house.free()


func test_paths_and_distances() -> void:
	var house := _house()
	var graph := HouseGraph.from_scene(house)
	house.free()  # the graph keeps no reference to the scene
	check_eq(graph.path("room3", "room2"), ["corridor", "dining", "room2"], "room3 to room2")
	check_eq(graph.distance("storage", "kitchen"), 3, "storage to kitchen")
	check_eq(graph.distance("room1", "room1"), 0, "same room")
	check_eq(graph.path("room1", "room1"), [], "same room path")
	check_eq(graph.distance("room1", "nowhere"), -1, "unknown room")
	check_eq(graph.room_at(Vector3(50.0, 1.0, 50.0)), "", "outside every room")


func test_markers_lie_in_their_rooms() -> void:
	var house := _house()
	var graph := HouseGraph.from_scene(house)
	var count := func(group: String) -> int: return _markers(house, group).size()
	check(count.call("cabinet_spot") >= 6, "six or more cabinets")
	check_eq(count.call("supply_spot"), 1, "supply spots")
	check_eq(count.call("candle_spot"), 5, "candle spots")
	check_eq(count.call("hatch_spot"), 1, "hatch spots")
	var cabinets := {}
	for m: Marker3D in _markers(house, "cabinet_spot"):
		var room := graph.room_at(m.global_position)
		cabinets[room] = cabinets.get(room, 0) + 1
	check_eq(cabinets, {"kitchen": 4, "bathroom": 1, "room2": 1}, "cabinet rooms")
	var at := func(group: String, room: String) -> void:
		for m: Marker3D in _markers(house, group):
			check_eq(graph.room_at(m.global_position), room, "%s %s" % [group, m.name])
	at.call("spawn", "living")
	at.call("supply_spot", "entrance")
	at.call("candle_spot", "living")
	at.call("hatch_spot", "living")
	var clues := ["room3", "shed", "storage"]
	var clue_ids := []
	for m: Marker3D in _markers(house, "clue_spot"):
		clue_ids.append(m.get_meta("clue"))
		check_eq(graph.room_at(m.global_position), clues[m.get_meta("clue")], "clue %s" % m.name)
	clue_ids.sort()
	check_eq(clue_ids, [0, 1, 2], "clue ids")
	var scares := {}
	for m: Marker3D in _markers(house, "scare_spot"):
		var id: String = m.get_meta("scare")
		scares[id] = scares.get(id, 0) + 1
		check_eq(graph.room_at(m.global_position), SCARE_ROOMS.get(id, "?"), "scare %s" % id)
	var want := {}
	for id: String in SCARE_ROOMS:
		want[id] = 2 if id in ["walker", "mattress"] else 1
	check_eq(scares, want, "scare spots")
	for m: Marker3D in _markers(house, "doorway"):
		var rooms: Array = m.get_meta("rooms")
		check(rooms[0] != "" and rooms[0] < rooms[1], "doorway %s rooms sorted" % m.name)
	house.free()
