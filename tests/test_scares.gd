## Scare set II in a solo game in the house, on the offline peer.
extends TestCase

const DIR := "res://scenes/scares"
const SET_II := ["face", "photo", "mattress", "hands", "shadow", "curtains", "knocking"]

var main: Node
var system: Node
var player: Player


func test_every_scare_in_the_table_has_a_scene() -> void:
	var ids := []
	for file in preload("res://scripts/main.gd").scene_files(DirAccess.get_files_at(DIR)):
		var scare: Scare = (load(DIR.path_join(file)) as PackedScene).instantiate()
		ids.append(scare.id)
		scare.free()
	for row: Dictionary in ScareDirector.SCARES:
		check(row.id in ids, "a scene for %s" % row.id)


func test_each_plays_and_resets_at_its_marker() -> void:
	await _setup()
	for id: String in SET_II:
		check(system.scares.has(id), "%s placed" % id)
		system._play(id, 1, player.global_position)
		_run(system.scares[id], 10.0)
		system.scares[id].reset()
	var scares: Dictionary = system.scares
	check(scares["photo"].figure.get_node("Mesh").mesh != null, "the kit's figure")
	check(scares["mattress"].mattress.mesh != null, "the kit's mattress")
	check(not scares["face"].face.visible, "face gone")
	check(not scares["photo"].figure.visible, "photo figure gone")
	check_eq(scares["mattress"].step, 0, "mattress back where it lay")
	check(not scares["hands"].hands.visible, "hands gone")
	check(not scares["shadow"].shadow.visible, "shadow gone")
	check(not scares["curtains"].behind.visible, "curtains still")
	await _teardown()


func test_each_plays_and_resets_without_its_marker() -> void:
	await _setup()
	for scare: Node in system.scares.values():
		scare.free()
	system.scares.clear()
	var empty := Node3D.new()
	main.world.add_child(empty)
	system.place_scares(empty)
	for id: String in SET_II:
		system._play(id, 1, Vector3.ZERO)
		if system.scares.has(id):
			_run(system.scares[id], 10.0)
	system._reset_scares()
	check(not system.scares.has("mattress"), "the mattress needs its markers")
	check(system.scares.has("photo"), "the photo plays at the photographer")
	await _teardown()


func test_mattress_moves_only_while_nobody_watches() -> void:
	await _setup()
	var mattress: Node3D = system.scares["mattress"]
	var start: Transform3D = mattress.mattress.global_transform
	player.global_position = mattress.global_position + Vector3(0, 0, -4)
	_face(mattress.global_position)
	check(mattress.watched(), "watched")
	mattress.play(player)
	mattress.play(player)
	_run(mattress, 2.0)
	check_eq(mattress.step, 0, "it waits while watched")
	check(mattress.mattress.global_transform.is_equal_approx(start), "and has not moved")
	player.rotate_y(PI)
	mattress._process(0.1)
	check_eq(mattress.step, 1, "it stands up when nobody looks")
	mattress._process(0.1)
	check_eq(mattress.step, 2, "then comes closer")
	var near: Vector3 = mattress.mattress.global_position
	check(near.distance_to(start.origin) > 2.0, "nearer the house")
	mattress.play(player)
	mattress._process(0.1)
	check_eq(mattress.step, 2, "no further than its last marker")
	await _teardown()


func test_face_plays_as_its_cabinet_is_sealed() -> void:
	await _setup()
	var face: Node3D = system.scares["face"]
	check(face.cabinet != Vector3.INF, "a cabinet was picked")
	var other := Vector3.INF
	for node: Node3D in tree.get_nodes_in_group(&"cabinet_spot"):
		if not node.global_position.is_equal_approx(face.cabinet):
			other = node.global_position
	system._on_world_event("seal", other + Vector3(0, -0.5, 0))
	check(not face.face.visible, "another cabinet shows nothing")
	system._on_world_event("seal", face.cabinet + Vector3(0, -0.5, 0))
	check(face.face.visible, "the face shows")
	_run(face, 1.0)
	check(not face.face.visible, "for a moment")
	await _teardown()


func test_photo_shows_the_figure_at_the_far_wall() -> void:
	await _setup()
	var photo: Node3D = system.scares["photo"]
	check(photo.wants("photo", player.head.global_position), "it answers a flash")
	var area: Node3D = null
	for node: Node3D in tree.get_nodes_in_group(&"room"):
		if node.get_meta("room_id") == "room2":
			area = node
	var middle: Vector3 = area.get_child(0).global_position
	player.global_position = Vector3(middle.x, 0.05, middle.z - 2.5)
	_face(player.global_position + Vector3(0, 0, 1))
	await tree.physics_frame
	photo.play(player)
	check(photo.figure.visible, "the figure shows")
	var distance := player.global_position.distance_to(photo.figure.global_position)
	check(distance >= photo.min_distance, "at the far end: %.1f m" % distance)
	_run(photo, 0.5)
	check(not photo.figure.visible, "gone with the light")
	await _teardown()


func test_glimpse_picks_a_doorway_in_sight_but_off_the_look() -> void:
	await _setup()
	var glimpse: Node3D = system.scares["glimpse"]
	var graph: HouseGraph = system._graph
	var picked := 0
	for room: String in ["living", "corridor", "kitchen", "room1"]:
		player.global_position = _middle(room) + Vector3(0, 0.05, 0)
		var near := graph.neighbours(room)
		for step in 24:
			player.rotation.y = step * TAU / 24.0
			player.head.rotation = Vector3.ZERO
			await tree.physics_frame
			var at: Vector3 = glimpse.aim(player)
			if not at.is_finite():
				continue
			picked += 1
			check(glimpse.fits(player, at), "%s: at the edge of the torch" % room)
			check(glimpse._clear(player, at), "%s: in sight" % room)
			var door := false
			for d: Dictionary in graph.doorways.values():
				if d.position.is_equal_approx(at):
					door = d.rooms[0] in near or d.rooms[1] in near
			check(door, "%s: a doorway of a room next door" % room)
	check(picked > 0, "it found somewhere")
	player.global_position = Vector3(0, 0.05, 0)
	player.rotation = Vector3.ZERO
	var eye: Vector3 = player.head.global_position
	var edge: float = player.flashlight.spot_angle
	var off := func(degrees: float, metres: float) -> Vector3:
		var side := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees))
		return eye + side * metres - Vector3.UP * glimpse.chest
	check(glimpse.fits(player, off.call(edge, 6.0)), "on the beam's edge at 6 m")
	check(glimpse.fits(player, off.call(edge - 5.0, 6.0)), "just inside the beam")
	check(glimpse.fits(player, off.call(edge + 5.0, 6.0)), "just outside the beam")
	check(not glimpse.fits(player, off.call(edge - 7.0, 6.0)), "not well inside the beam")
	check(not glimpse.fits(player, off.call(edge + 7.0, 6.0)), "not out in the dark")
	check(not glimpse.fits(player, off.call(0.0, 6.0)), "not straight ahead")
	check(not glimpse.fits(player, off.call(edge, 3.0)), "not too near")
	check(not glimpse.fits(player, off.call(edge, 10.0)), "not too far")
	await _teardown()


func test_glimpse_shows_to_its_target_until_looked_at() -> void:
	await _setup()
	var glimpse: Node3D = system.scares["glimpse"]
	player.global_position = Vector3(0, 0.05, 0)
	player.rotation = Vector3.ZERO
	glimpse.spot = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(30.0)) * 6.0
	player.set_multiplayer_authority(2)
	glimpse.play(player)
	check(not glimpse.figure.visible, "nobody else sees it")
	player.set_multiplayer_authority(1)
	glimpse.play(player)
	check(glimpse.figure.visible, "the target does")
	glimpse._process(0.1)
	check(glimpse.figure.visible, "while it stays off the look")
	_face(glimpse.spot)
	glimpse._process(0.1)
	check(not glimpse.figure.visible, "gone when looked at")
	player.rotation = Vector3.ZERO
	glimpse.play(player)
	_run(glimpse, glimpse.max_time + 0.1)
	check(not glimpse.figure.visible, "gone when its time is up")
	await _teardown()


func test_tank_knocks_back_one_more() -> void:
	await _setup()
	var knocking: Node3D = system.scares["knocking"]
	knocking.tank.use(player)
	knocking.tank.use(player)
	knocking._process(0.5)
	check_eq(knocking.answered, 0, "it waits for quiet")
	knocking._process(knocking.answer_after)
	check_eq(knocking.answered, 3, "two knocks, three back")
	await _teardown()


func test_shadow_slides_away_from_the_torch() -> void:
	await _setup()
	var shadow: Node3D = system.scares["shadow"]
	shadow.play(player)
	player.global_position = shadow.global_position + Vector3(0, 0, -2.5)
	player.flashlight.visible = false
	_run(shadow, 1.0)
	check(shadow.shadow.visible, "it lies there in the dark")
	player.flashlight.visible = true
	_face(shadow.global_position)
	player.head.rotation.x = -0.5
	_run(shadow, 2.0)
	check(not shadow.shadow.visible, "and slides off in the light")
	await _teardown()


func test_a_new_night_resets_the_scares() -> void:
	await _setup()
	system._process(0.1)
	var curtains: Node3D = system.scares["curtains"]
	var mattress: Node3D = system.scares["mattress"]
	curtains.play(player)
	mattress.step = 2
	main.get_node("Systems/Night").start_night(1)
	system._process(0.1)
	check(not curtains.behind.visible, "the curtains are still")
	check_eq(mattress.step, 0, "the mattress lies back in the grass")
	await _teardown()


func test_kit_cabinets_draw_no_box() -> void:
	await _setup()
	var hidden := 0
	for cabinet: Node in main.get_node("Systems/Night")._cabinets.values():
		var box := cabinet.get_child(0) as MeshInstance3D
		if box.material_override and box.material_override.albedo_color.a == 0.0:
			hidden += 1
			check(cabinet.get_child(1) is CollisionShape3D, "it still collides")
	check_eq(hidden, 4, "the kitchen's four")
	await _teardown()


func _setup() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	main.solo()
	await tree.process_frame
	await tree.process_frame
	system = main.get_node("Systems/Occupant")
	player = main.players.get_node("1")
	system.rng.seed = 50


## The middle of `room`'s floor box.
func _middle(room: String) -> Vector3:
	for node: Node3D in tree.get_nodes_in_group(&"room"):
		if node.get_meta("room_id") == room:
			var middle: Vector3 = node.get_child(0).global_position
			return Vector3(middle.x, 0.0, middle.z)
	return Vector3.ZERO


## Turns the player (not the head) to look across at `at`.
func _face(at: Vector3) -> void:
	var flat := Vector3(at.x, player.global_position.y, at.z)
	player.look_at(flat, Vector3.UP)
	player.head.rotation = Vector3.ZERO


## Steps a scare's own countdowns by `seconds`, in tenths.
func _run(scare: Node, seconds: float) -> void:
	if scare.has_method("_process"):
		for i in roundi(seconds * 10.0):
			scare._process(0.1)


func _teardown() -> void:
	main.show_menu("")
	await tree.process_frame
	main.free()
