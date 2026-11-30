## The house as plain data: room boxes and the doorways between them.
## Built once from the house scene's `room` areas and `doorway` markers; keeps no node.
class_name HouseGraph
extends RefCounted

## doorway id -> {"position": Vector3, "rooms": Array, "salt": bool}
var doorways := {}
## [room_id, AABB], smallest first, so a room inside another (the shed in the
## backyard) wins over the one around it.
var _rooms: Array = []
## room_id -> sorted Array of neighbouring room_ids.
var _neighbours := {}


## Reads every `room` Area3D and `doorway` Marker3D under `house`. The house must
## be in the tree.
static func from_scene(house: Node) -> HouseGraph:
	var graph := HouseGraph.new()
	for node in house.find_children("*", "Area3D", true, false):
		if not node.is_in_group("room"):
			continue
		var area := node as Area3D
		for shape: CollisionShape3D in area.find_children("*", "CollisionShape3D", false, false):
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var box := (area.global_transform * shape.transform) * AABB(-size / 2.0, size)
			graph._rooms.append([String(area.get_meta("room_id")), box])
			graph._neighbours[String(area.get_meta("room_id"))] = []
	graph._rooms.sort_custom(
		func(p: Array, q: Array) -> bool: return p[1].get_volume() < q[1].get_volume()
	)
	for node in house.find_children("*", "Marker3D", true, false):
		if node.is_in_group("doorway"):
			graph._add_doorway(node.global_position, node.get_meta("rooms"), node.get_meta("salt"))
	for room: String in graph._neighbours:
		graph._neighbours[room].sort()
	return graph


## Doorway id: the two room ids in alphabetical order, joined with a bar.
static func doorway_id(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


func _add_doorway(position: Vector3, rooms: Array, salt: bool) -> void:
	var a: String = rooms[0]
	var b: String = rooms[1]
	doorways[doorway_id(a, b)] = {"position": position, "rooms": [a, b], "salt": salt}
	_neighbours[a].append(b)
	_neighbours[b].append(a)


## Every room id.
func rooms() -> Array:
	return _neighbours.keys()


## The room holding `position`, or "" outside every room.
func room_at(position: Vector3) -> String:
	for room: Array in _rooms:
		if (room[1] as AABB).has_point(position):
			return room[0]
	return ""


func neighbours(room: String) -> Array:
	return _neighbours.get(room, [])


## The rooms walked through from `from` to `to`: `to` last, `from` left out.
## Empty when they are the same room or not connected.
func path(from: String, to: String) -> Array:
	var came_from := {from: ""}
	var queue := [from]
	while not queue.is_empty():
		var room: String = queue.pop_front()
		if room == to:
			break
		for next: String in neighbours(room):
			if not came_from.has(next):
				came_from[next] = room
				queue.append(next)
	if from == to or not came_from.has(to):
		return []
	var steps := [to]
	while came_from[steps[0]] != from:
		steps.push_front(came_from[steps[0]])
	return steps


## Doors crossed from `from` to `to`; -1 when not connected.
func distance(from: String, to: String) -> int:
	if from == to:
		return 0
	var steps := path(from, to)
	return steps.size() if not steps.is_empty() else -1


## The id of the doorway joining two neighbouring rooms, or "".
func doorway_between(a: String, b: String) -> String:
	var id := doorway_id(a, b)
	return id if doorways.has(id) else ""
