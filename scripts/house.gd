## Grey-box rental house (fictional), built from the tables below at _ready.
## x runs east, z runs from the street (z < 0) to the back fence. Units are metres.
## Each room gets a floor, four walls and a ceiling (outdoor areas get none of those),
## and walls are cut wherever an opening (door or window) lies on them.
extends Node3D

const WALL_H := 2.7
const WALL_T := 0.1
const DOOR_W := 0.9
const DOOR_H := 2.1
const SILL := 0.9

const CARPET := Color(0.16, 0.16, 0.17)
const BOARDS := Color(0.42, 0.2, 0.12)
const TILE_BLACK := Color(0.05, 0.05, 0.06)
const CREAM := Color(0.86, 0.82, 0.68)
const WHITE := Color(0.88, 0.88, 0.86)
const CONCRETE := Color(0.5, 0.5, 0.48)
const GRASS := Color(0.16, 0.26, 0.11)
const WOOD := Color(0.3, 0.22, 0.14)
const STUDS := Color(0.55, 0.45, 0.32)
const BRICK_PAINT := Color(0.78, 0.76, 0.72)

## name, floor rect (x, z, width, depth), floor colour, optional wall colour.
const ROOMS := [
	["Entrance", Rect2(4.0, 0.0, 4.4, 1.9), BOARDS],
	["Room1", Rect2(0.0, 0.0, 4.0, 3.7), CARPET],
	["Living", Rect2(4.0, 1.9, 4.4, 3.0), CARPET],
	["Room2", Rect2(0.0, 3.7, 4.0, 6.1), CARPET],
	["Dining", Rect2(4.0, 4.9, 3.0, 4.9), BOARDS],
	["Nook", Rect2(7.0, 4.9, 1.4, 1.6), BOARDS],
	["Bathroom", Rect2(7.0, 6.5, 2.7, 3.3), TILE_BLACK],
	["Corridor", Rect2(0.0, 9.8, 6.6, 1.7), BOARDS],
	["Kitchen", Rect2(0.0, 11.5, 3.5, 1.8), CREAM],
	["Room3", Rect2(6.6, 9.8, 1.4, 2.4), CARPET],
	["Storage", Rect2(8.0, 9.8, 1.7, 3.1), CONCRETE, STUDS],
	["Shed", Rect2(1.0, 19.5, 3.0, 2.0), CONCRETE, WOOD],
]

## Outdoor areas: name, rect, ground colour (drawn just above the lawn).
const YARDS := [
	["FrontYard", Rect2(-1.0, -6.0, 13.0, 6.0), GRASS],
	["SidePath", Rect2(9.9, 0.0, 1.4, 11.5), CONCRETE],
	["Backyard", Rect2(-1.0, 13.3, 13.0, 8.7), GRASS],
]

## Openings: centre on a wall line (x, z), width, bottom, top.
const OPENINGS := [
	[Vector2(6.2, 0.0), DOOR_W, 0.0, DOOR_H],  # front door
	[Vector2(6.2, 1.9), DOOR_W, 0.0, DOOR_H],  # entrance -> living
	[Vector2(4.0, 1.0), DOOR_W, 0.0, DOOR_H],  # entrance -> room 1
	[Vector2(5.5, 4.9), DOOR_W, 0.0, DOOR_H],  # living -> dining
	[Vector2(4.0, 4.3), DOOR_W, 0.0, DOOR_H],  # living -> room 2
	[Vector2(7.0, 5.7), DOOR_W, 0.0, DOOR_H],  # dining -> nook
	[Vector2(7.7, 6.5), DOOR_W, 0.0, DOOR_H],  # nook -> bathroom
	[Vector2(5.3, 9.8), DOOR_W, 0.0, DOOR_H],  # dining -> corridor
	[Vector2(1.7, 11.5), DOOR_W, 0.0, DOOR_H],  # corridor -> kitchen
	[Vector2(4.6, 11.5), DOOR_W, 0.0, DOOR_H],  # back door
	[Vector2(6.6, 10.6), DOOR_W, 0.0, DOOR_H],  # corridor -> room 3
	[Vector2(9.7, 11.3), DOOR_W, 0.0, DOOR_H],  # storage, outside only
	[Vector2(2.5, 19.5), DOOR_W, 0.0, DOOR_H],  # shed
	[Vector2(2.0, 0.0), 2.2, SILL, DOOR_H],  # room 1 bay window
	[Vector2(5.8, 11.5), 1.2, SILL, DOOR_H],  # corridor long window
	[Vector2(0.0, 10.65), 1.2, SILL, DOOR_H],  # corridor end window
]

## Lot fence: from, to (x, z). The front gap is the gate.
const FENCE := [
	[Vector2(-1.0, -6.0), Vector2(5.6, -6.0)],
	[Vector2(6.8, -6.0), Vector2(12.0, -6.0)],
	[Vector2(-1.0, -6.0), Vector2(-1.0, 22.0)],
	[Vector2(12.0, -6.0), Vector2(12.0, 22.0)],
	[Vector2(-1.0, 22.0), Vector2(12.0, 22.0)],
	[Vector2(-1.0, 0.0), Vector2(0.0, 0.0)],
	[Vector2(-1.0, 10.8), Vector2(0.0, 10.8)],
]

## Room node -> room_id, surface, reverb, indoor.
const ROOM_DATA := {
	"Entrance": ["entrance", "wood", "hall", true],
	"Room1": ["room1", "carpet", "room", true],
	"Living": ["living", "carpet", "room", true],
	"Room2": ["room2", "carpet", "room", true],
	"Dining": ["dining", "wood", "room", true],
	"Nook": ["nook", "wood", "small", true],
	"Bathroom": ["bathroom", "tile", "tile", true],
	"Corridor": ["corridor", "wood", "hall", true],
	"Kitchen": ["kitchen", "tile", "tile", true],
	"Room3": ["room3", "carpet", "small", true],
	"Storage": ["storage", "concrete", "small", false],
	"Shed": ["shed", "concrete", "small", false],
	"FrontYard": ["front_yard", "grass", "outside", false],
	"SidePath": ["side_path", "concrete", "outside", false],
	"Backyard": ["backyard", "grass", "outside", false],
}

## Room areas wider than their floor: the outside ones reach the house walls,
## so every door opens into a room. A smaller room inside a bigger one wins.
const AREA_RECTS := {
	"SidePath": Rect2(8.4, 0.0, 3.6, 10.8),
	"Backyard": Rect2(-1.0, 10.8, 13.0, 11.2),
}
const AREA_BOTTOM := -0.5
const AREA_H := 4.0

## Open ground joining two rooms (no door): where its marker goes, the two rooms.
const OPEN_EDGES := [
	[Vector2(10.6, 0.0), "front_yard", "side_path"],
	[Vector2(10.6, 10.8), "backyard", "side_path"],
]

## Doorways that take a salt line: the inside doors and the back door.
const SALT := [
	"entrance|room1",
	"entrance|living",
	"living|room2",
	"dining|living",
	"bathroom|nook",
	"corridor|dining",
	"corridor|kitchen",
	"corridor|room3",
	"backyard|corridor",
]

## Markers: room node, group, position, metadata.
const MARKERS := [
	["Kitchen", "cabinet_spot", Vector3(0.5, 0.45, 12.9), {}],
	["Kitchen", "cabinet_spot", Vector3(1.3, 0.45, 12.9), {}],
	["Kitchen", "cabinet_spot", Vector3(2.1, 0.45, 12.9), {}],
	["Kitchen", "cabinet_spot", Vector3(2.9, 0.45, 12.9), {}],
	["Bathroom", "cabinet_spot", Vector3(9.3, 0.8, 9.4), {}],
	["Room2", "cabinet_spot", Vector3(0.4, 0.8, 9.3), {}],
	["Entrance", "supply_spot", Vector3(7.6, 0.2, 0.8), {}],
	["Room3", "clue_spot", Vector3(7.5, 0.8, 11.8), {"clue": 0}],
	["Shed", "clue_spot", Vector3(3.4, 0.8, 21.0), {"clue": 1}],
	["Storage", "clue_spot", Vector3(8.2, 1.4, 12.5), {"clue": 2}],
	["Living", "candle_spot", Vector3(7.7, 0.05, 2.8), {}],
	["Living", "candle_spot", Vector3(7.5, 0.05, 3.1), {}],
	["Living", "candle_spot", Vector3(7.45, 0.05, 3.4), {}],
	["Living", "candle_spot", Vector3(7.5, 0.05, 3.7), {}],
	["Living", "candle_spot", Vector3(7.7, 0.05, 4.0), {}],
	["Living", "hatch_spot", Vector3(7.8, 0.4, 3.4), {}],
	["Corridor", "scare_spot", Vector3(0.6, 0.0, 10.65), {"scare": "walker"}],
	["Corridor", "scare_spot", Vector3(6.0, 0.0, 10.65), {"scare": "walker"}],
	["Living", "scare_spot", Vector3(7.85, 0.4, 3.4), {"scare": "hatch"}],
	["Backyard", "scare_spot", Vector3(1.5, 0.0, 17.5), {"scare": "mattress"}],
	["Backyard", "scare_spot", Vector3(5.0, 0.0, 14.5), {"scare": "mattress"}],
	["Storage", "scare_spot", Vector3(8.1, 1.2, 11.0), {"scare": "hands"}],
	["Room2", "scare_spot", Vector3(2.0, 0.02, 7.4), {"scare": "shadow"}],
	["Room1", "scare_spot", Vector3(2.0, 1.5, 0.2), {"scare": "curtains"}],
	["Storage", "scare_spot", Vector3(9.3, 0.8, 12.4), {"scare": "knocking"}],
]

var _materials := {}


func _ready() -> void:
	_box(self, Vector3(5.5, -0.05, 8.0), Vector3(13.0, 0.1, 28.0), GRASS).name = "Ground"
	for row: Array in YARDS:
		var yard := _area(row[0])
		var r: Rect2 = row[1]
		_flat(yard, r, 0.005, row[2])
	var lines := {}
	for row: Array in ROOMS:
		var room := _area(row[0])
		var r: Rect2 = row[1]
		_box(room, _at(r.get_center(), 0.0), Vector3(r.size.x, 0.04, r.size.y), row[2])
		_box(room, _at(r.get_center(), WALL_H + 0.05), Vector3(r.size.x, 0.1, r.size.y), WHITE)
		if row.size() > 3:
			# Own-colour walls sit just inside the rect, behind any shared white wall.
			var c := _corners(r.grow(-WALL_T))
			for i in 4:
				_wall(room, c[i], c[(i + 1) % 4], row[3])
		else:
			var c := _corners(r)
			for i in 4:
				_add_line(lines, c[i], c[(i + 1) % 4])
		var light := OmniLight3D.new()
		light.position = _at(r.get_center(), WALL_H - 0.3)
		light.light_color = Color(1.0, 0.85, 0.65)
		light.light_energy = 0.35
		light.omni_range = maxf(r.size.x, r.size.y) + 1.0
		room.add_child(light)
	_build_lines(lines)
	for f: Array in FENCE:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var size := Vector3(absf(b.x - a.x) + 0.08, 1.6, absf(b.y - a.y) + 0.08)
		_box(get_node("Backyard"), _at((a + b) / 2.0, 0.8), size, WOOD)
	_props()
	_markers()


## Room areas, then a doorway in every door (its rooms found from the areas
## either side), then the markers.
func _markers() -> void:
	for room_name: String in ROOM_DATA:
		var data: Array = ROOM_DATA[room_name]
		var r: Rect2 = AREA_RECTS.get(room_name, _floor_rect(room_name))
		var area := Area3D.new()
		area.name = "RoomArea"
		area.add_to_group("room")
		area.set_meta("room_id", data[0])
		area.set_meta("surface", data[1])
		area.set_meta("reverb", data[2])
		area.set_meta("indoor", data[3])
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(r.size.x, AREA_H, r.size.y)
		shape.position = _at(r.get_center(), AREA_BOTTOM + AREA_H / 2.0)
		area.add_child(shape)
		get_node(room_name).add_child(area)
	var graph := HouseGraph.from_scene(self)
	var doorways := _area("Doorways")
	for o: Array in OPENINGS:
		if o[2] > 0.0:
			continue  # a window
		var at: Vector2 = o[0]
		var step := Vector2(0.0, 0.3)
		var a := graph.room_at(to_global(_at(at - step, 1.0)))
		var b := graph.room_at(to_global(_at(at + step, 1.0)))
		if a == b:  # the door is in a wall running along z
			step = Vector2(0.3, 0.0)
			a = graph.room_at(to_global(_at(at - step, 1.0)))
			b = graph.room_at(to_global(_at(at + step, 1.0)))
		_doorway(doorways, at, a, b)
	for edge: Array in OPEN_EDGES:
		_doorway(doorways, edge[0], edge[1], edge[2])
	for row: Array in MARKERS:
		var marker := Marker3D.new()
		marker.name = String(row[1]).to_pascal_case()
		marker.position = row[2]
		marker.add_to_group(row[1])
		for key: String in row[3]:
			marker.set_meta(key, row[3][key])
		get_node(row[0]).add_child(marker, true)


func _doorway(parent: Node3D, at: Vector2, a: String, b: String) -> void:
	var id := HouseGraph.doorway_id(a, b)
	var marker := Marker3D.new()
	marker.name = id.replace("|", "-")
	marker.position = _at(at, 0.0)
	marker.add_to_group("doorway")
	marker.set_meta("rooms", [a, b] if a < b else [b, a])
	marker.set_meta("salt", id in SALT)
	parent.add_child(marker, true)


func _floor_rect(room_name: String) -> Rect2:
	for row: Array in ROOMS + YARDS:
		if row[0] == room_name:
			return row[1]
	return Rect2()


func _props() -> void:
	var living := get_node("Living")
	var fireplace := _box(living, Vector3(8.15, 0.6, 3.4), Vector3(0.5, 1.2, 1.4), BRICK_PAINT)
	fireplace.name = "Fireplace"
	var hatch := _box(fireplace, Vector3(-0.26, -0.2, 0.0), Vector3(0.04, 0.4, 0.4), TILE_BLACK)
	hatch.name = "Hatch"
	for i in 4:
		var spawn := Marker3D.new()
		spawn.name = "Spawn%d" % (i + 1)
		spawn.position = Vector3(4.8 + i * 0.8, 0.1, 3.8)
		spawn.add_to_group("spawn")
		living.add_child(spawn)
	var kitchen := get_node("Kitchen")
	_box(kitchen, Vector3(1.75, 0.45, 13.0), Vector3(3.3, 0.9, 0.5), CREAM)
	_box(kitchen, Vector3(1.75, 0.92, 13.0), Vector3(3.3, 0.04, 0.55), TILE_BLACK)
	var yard := get_node("Backyard")
	var pole := StaticBody3D.new()
	pole.name = "Clothesline"
	pole.position = Vector3(6.0, 1.1, 17.0)
	var mesh := MeshInstance3D.new()
	mesh.mesh = CylinderMesh.new()
	(mesh.mesh as CylinderMesh).top_radius = 0.04
	(mesh.mesh as CylinderMesh).bottom_radius = 0.04
	(mesh.mesh as CylinderMesh).height = 2.2
	mesh.material_override = _mat(CONCRETE)
	pole.add_child(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	(shape.shape as CylinderShape3D).radius = 0.04
	(shape.shape as CylinderShape3D).height = 2.2
	pole.add_child(shape)
	yard.add_child(pole)


func _corners(r: Rect2) -> Array:
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]


## Collects a white wall edge by its line, so walls shared by two rooms are built once.
func _add_line(lines: Dictionary, a: Vector2, b: Vector2) -> void:
	var horizontal := is_equal_approx(a.y, b.y)
	var at := a.y if horizontal else a.x
	var key := "%s%.2f" % ["h" if horizontal else "v", at]
	if not lines.has(key):
		lines[key] = [horizontal, at, []]
	var lo := minf(a.x, b.x) if horizontal else minf(a.y, b.y)
	var hi := maxf(a.x, b.x) if horizontal else maxf(a.y, b.y)
	lines[key][2].append([lo, hi])


## Merges the overlapping edges on each line and builds each merged run once.
func _build_lines(lines: Dictionary) -> void:
	var walls := _area("Walls")
	for line: Array in lines.values():
		var at: float = line[1]
		var spans: Array = line[2]
		spans.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var merged := [spans[0].duplicate()]
		for span: Array in spans.slice(1):
			if span[0] <= merged[-1][1] + 0.001:
				merged[-1][1] = maxf(merged[-1][1], span[1])
			else:
				merged.append(span.duplicate())
		for span: Array in merged:
			if line[0]:
				_wall(walls, Vector2(span[0], at), Vector2(span[1], at), WHITE)
			else:
				_wall(walls, Vector2(at, span[0]), Vector2(at, span[1]), WHITE)


func _area(area_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = area_name
	add_child(node)
	return node


## Walls along a to b, cut around every opening that lies on that line.
func _wall(parent: Node3D, a: Vector2, b: Vector2, color: Color) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var cuts := []
	for o: Array in OPENINGS:
		var rel: Vector2 = o[0] - a
		var along := rel.dot(dir)
		if absf(rel.cross(dir)) < WALL_T + 0.01 and along > 0.0 and along < length:
			cuts.append([along - o[1] / 2.0, along + o[1] / 2.0, o[2], o[3]])
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var start := 0.0
	for cut: Array in cuts:
		_segment(parent, a, dir, length, [start, cut[0], 0.0, WALL_H], color)
		_segment(parent, a, dir, length, [cut[0], cut[1], 0.0, cut[2]], color)
		_segment(parent, a, dir, length, [cut[0], cut[1], cut[3], WALL_H], color)
		if cut[2] > 0.0:  # window: an invisible pane so nobody climbs through
			_segment(parent, a, dir, length, [cut[0], cut[1], cut[2], cut[3]], Color.TRANSPARENT)
		start = cut[1]
	_segment(parent, a, dir, length, [start, length, 0.0, WALL_H], color)


## One solid piece of wall: span = [from, to, bottom, top] along the wall.
func _segment(
	parent: Node3D, a: Vector2, dir: Vector2, length: float, span: Array, color: Color
) -> void:
	var from: float = span[0]
	var to: float = span[1]
	if to - from < 0.01 or span[3] - span[2] < 0.01:
		return
	# Only the wall's own ends overlap the corner, so doorways keep their width.
	var extra := (WALL_T / 2.0 if from <= 0.0 else 0.0) + (WALL_T / 2.0 if to >= length else 0.0)
	var mid := a + dir * (from + to) / 2.0
	var long := to - from + extra
	var height: float = span[3] - span[2]
	var size := (
		Vector3(long, height, WALL_T) if absf(dir.x) > 0.5 else Vector3(WALL_T, height, long)
	)
	_box(parent, _at(mid, span[2] + height / 2.0), size, color)


## A visual-only floor patch (no collision; the ground under it collides).
func _flat(parent: Node3D, r: Rect2, y: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = PlaneMesh.new()
	(mesh.mesh as PlaneMesh).size = r.size
	mesh.position = _at(r.get_center(), y)
	mesh.material_override = _mat(color)
	parent.add_child(mesh)


## A solid box with collision, centred at pos (local to parent). A transparent
## colour gives collision only.
func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	if color.a > 0.0:
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		(mesh.mesh as BoxMesh).size = size
		mesh.material_override = _mat(color)
		body.add_child(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	parent.add_child(body)
	return body


func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		_materials[color] = m
	return _materials[color]
