## The Occupant system in a solo game in the house, on the offline peer.
extends TestCase

var main: Node
var system: Node
var player: Player
var played: Array = []
var rooms: Array = []


func test_ten_minutes_of_scares_and_roaming() -> void:
	await _setup()
	system.scare_played.connect(func(id: String) -> void: played.append(id))
	system.room_changed.connect(func(to: String) -> void: rooms.append(to))
	for i in 600:
		system._process(1.0)
	check(played.size() >= 5, "scares fired: %s" % [played])
	for i in range(1, played.size()):
		check(played[i] != played[i - 1], "%s twice running" % played[i])
	var seen := {}
	for to: String in rooms:
		seen[to] = true
	check(seen.size() >= 2, "the Occupant changed rooms: %s" % [rooms])
	check_eq(system.room, system.occupant.room, "every peer is told its room")
	await _teardown()


func test_scares_are_placed_at_their_markers() -> void:
	await _setup()
	var ids: Array = system.scares.keys()
	ids.sort()
	check_eq(
		ids,
		[
			"breath",
			"curtains",
			"face",
			"glimpse",
			"hands",
			"hatch",
			"knocking",
			"mattress",
			"photo",
			"possum",
			"shadow",
			"silence",
			"walker"
		],
		"all placed"
	)
	var hatch_spot: Node3D = _marker("hatch")
	check(
		system.scares["hatch"].global_position.is_equal_approx(hatch_spot.global_position), "hatch"
	)
	var house_hatch: Node = main.world.find_child("Living", true, false).get_node("Fireplace/Hatch")
	for mesh: MeshInstance3D in house_hatch.find_children("*", "MeshInstance3D", true, false):
		check(not mesh.visible, "the house's own hatch is hidden: %s" % mesh.name)
	check(
		house_hatch.find_children("*", "CollisionShape3D", true, false).size() > 0,
		"and still collides"
	)
	await _teardown()


func test_a_scare_without_a_marker_is_skipped() -> void:
	await _setup()
	for scare: Node in system.scares.values():
		scare.free()
	system.scares.clear()
	var empty := Node3D.new()
	main.world.add_child(empty)
	system.place_scares(empty)
	var ids: Array = system.scares.keys()
	ids.sort()
	check_eq(
		ids,
		["breath", "face", "glimpse", "photo", "possum", "silence"],
		"only the ones with no marker"
	)
	await _teardown()


func test_every_scare_plays_and_resets() -> void:
	await _setup()
	var hushed: Array = []
	system.hush.connect(func(time: float) -> void: hushed.append(time))
	for id: String in system.scares:
		system._play(id, 1, Vector3.ZERO)
		for i in 10:
			if system.scares[id].has_method("_process"):
				system.scares[id]._process(0.5)
		system.scares[id].reset()
	check_eq(hushed.size(), 1, "silence hushed the insects")
	var walker: Node3D = system.scares["walker"]
	walker.play(player)
	check(walker.figure.visible, "the walker shows")
	for i in 40:
		walker._process(0.5)
	check(not walker.figure.visible, "and is gone at the far marker")
	var hatch: Node3D = system.scares["hatch"]
	player.global_position = hatch.global_position + Vector3(5, 0, 0)
	hatch.play(player)
	hatch._process(0.1)
	check(hatch.opened, "the hatch stands open")
	player.global_position = hatch.global_position + Vector3(-1, -0.4, 0)
	hatch._process(0.1)
	check(not hatch.opened, "and shuts when someone comes near")
	await _teardown()


func test_a_scare_with_nowhere_to_play_gives_its_turn_back() -> void:
	await _setup()
	system._process(0.1)
	system.scare_played.connect(func(id: String) -> void: played.append(id))
	var row: Dictionary
	for r: Dictionary in ScareDirector.SCARES:
		if r.id == "glimpse":
			row = r.duplicate()
	row.min_dread = 0.0
	system.director = ScareDirector.new(system.config, system._graph, system.rng, [row])
	system.director.scare.connect(system._on_scare)
	player.head.rotation.x = -PI / 2.0
	system._process(system.director.gap(1.0) + 0.1)
	check_eq(played, [], "looking at the floor: no doorway fits")
	check_eq(system.director.last, "", "its turn is given back")
	await _teardown()


func test_possess_hands_over_to_possession() -> void:
	await _setup()
	system.occupant.state = Occupant.State.POSSESSING
	system._on_possess(1)
	check_eq(player.state, Player.State.POSSESSED, "Possession started")
	check_eq(system.occupant.state, Occupant.State.POSSESSING, "waiting for it to end")
	main.get_node("Systems/Possession").possession.salt()
	check_eq(system.occupant.state, Occupant.State.RECOVERING, "told when it ended")
	await _teardown()


func test_possess_without_possession_recovers() -> void:
	await _setup()
	main.get_node("Systems/Possession").free()
	system.occupant.state = Occupant.State.POSSESSING
	system._on_possess(1)
	check_eq(player.state, Player.State.FREE, "nobody possessed")
	check_eq(system.occupant.state, Occupant.State.RECOVERING, "straight to recovering")
	await _teardown()


func test_dread_and_salt_go_through_night() -> void:
	await _setup()
	var night: Node = main.get_node("Systems/Night")
	night.night.dread = 0.7
	check(is_equal_approx(system.dread(), 0.7), "dread from Night")
	night._salted["entrance|room1"] = true
	system._on_salt_broken("entrance|room1")
	check(not night.salted().has("entrance|room1"), "the line is burnt")
	night.free()
	check_eq(system.dread(), 0.0, "0 without Night")
	system._process(1.0)
	await _teardown()


func test_a_new_night_restarts_the_occupant() -> void:
	await _setup()
	system._process(0.1)
	var before: Occupant = system.occupant
	main.get_node("Systems/Night").start_night(1)
	system._process(0.1)
	check(system.occupant != before, "a fresh Occupant")
	await _teardown()


func test_nothing_happens_once_the_night_is_finished() -> void:
	await _setup()
	system._process(0.1)
	system.scare_played.connect(func(id: String) -> void: played.append(id))
	main.get_node("Systems/Night").night.state = Night.State.WON
	var occupant: Occupant = system.occupant
	var state := occupant.state
	for i in 60:
		system._process(1.0)
	system._on_world_event("photo", player.global_position)
	check_eq(played, [], "no scares during the end card")
	check_eq(occupant.state, state, "the Occupant is frozen")
	check_eq(player.state, Player.State.FREE, "nobody possessed")
	await _teardown()


func test_windup_flickers_the_torch_and_hushes() -> void:
	await _setup()
	var hushed: Array = []
	system.hush.connect(func(time: float) -> void: hushed.append(time))
	var energy := player.flashlight.light_energy
	system._windup(1)
	check_eq(hushed, [system.config.possession_windup], "hushed for the windup")
	var dark := false
	for i in 50:
		system._flicker()
		dark = dark or player.flashlight.light_energy == 0.0
	check(dark, "the torch drops out")
	system._windup(0)
	check_eq(player.flashlight.light_energy, energy, "back after")
	await _teardown()


func test_flicker_survives_the_target_leaving() -> void:
	await _setup()
	system._windup(1)
	system._flicker()
	main.players.remove_child(player)
	player.free()
	system._flicker()
	check(system._torch == null, "lets go of the torch")
	await _teardown()


func _setup() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	main.solo()
	await tree.process_frame
	await tree.process_frame
	system = main.get_node("Systems/Occupant")
	player = main.players.get_node("1")
	system.rng.seed = 45


func _marker(id: String) -> Node3D:
	for node: Node3D in tree.get_nodes_in_group(&"scare_spot"):
		if node.get_meta("scare") == id:
			return node
	return null


func _teardown() -> void:
	main.show_menu("")
	await tree.process_frame
	main.free()
