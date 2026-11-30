## The Audio system in a solo game on the offline peer, with time moved by hand.
extends TestCase

var main: Node
var system: Node
var player: Player


func test_rooms_send_to_their_reverb_bus() -> void:
	await _setup()
	var areas := tree.get_nodes_in_group(&"room")
	check(areas.size() >= 15, "every room has an area")
	for area: Area3D in areas:
		var bus: StringName = system.REVERB_BUS[area.get_meta("reverb")]
		check(area.reverb_bus_enabled, "%s sends to reverb" % area.get_meta("room_id"))
		check_eq(area.reverb_bus_name, bus, "%s reverb bus" % area.get_meta("room_id"))
		check(AudioServer.get_bus_index(bus) >= 0, "%s exists" % bus)
	check_eq(_area("bathroom").reverb_bus_name, &"ReverbTile", "the bathroom echoes")
	check(AudioServer.get_bus_index(&"Muffled") >= 0, "Muffled exists")
	for bus: StringName in [&"Ambience", &"World", &"Footsteps", &"Voices", &"Scares"]:
		var muffled: StringName = system.muffled_bus(bus)
		check_eq(muffled, StringName("Muffled" + bus), "%s has its own muffled bus" % bus)
		check_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(muffled)), bus, "sends to it")
		check_eq(
			AudioServer.get_bus_effect_count(AudioServer.get_bus_index(muffled)), 1, "low-passed"
		)
	check_eq(system.muffled_bus(&"Master"), &"Muffled", "anything else uses plain Muffled")
	_teardown()


func test_muffled_by_graph_distance() -> void:
	await _setup()
	var next: String = main.graph.neighbours("living")[0]
	check(not system.muffled("living", "living"), "distance 0 is clear")
	check(system.muffled(next, "living"), "distance 1 is muffled")
	check(not system.muffled("", "living"), "outside every room is clear")
	var source: AudioStreamPlayer3D = system.play_at(&"knock", _centre(next))
	system._process(0.0)
	check_eq(source.bus, &"MuffledWorld", "a knock next door is muffled")
	var index := AudioServer.get_bus_index(&"MuffledWorld")
	check_eq(AudioServer.get_bus_send(index), &"World", "and still follows the World slider")
	player.global_position = _centre(next)
	system._process(0.0)
	check_eq(source.bus, &"World", "and clear from its own room")
	_teardown()


func test_drone_follows_the_doors() -> void:
	await _setup()
	var drone: Drone = system.drone
	if main.find_child("Occupant", true, false) == null:
		system._process(0.0)
		check(not drone.playing, "silent with no Occupant system")
	drone.set_distance(0)
	var near := drone.volume_db
	check(drone.playing, "plays with the Occupant in the room")
	drone.set_distance(2)
	check(drone.volume_db < near and drone.volume_db > -60.0, "quieter two doors away")
	check(drone.pitch_scale < drone.near_pitch, "and lower")
	drone.set_distance(5)
	check(not drone.playing, "silent five doors away")
	drone.set_distance(-1)
	check(not drone.playing, "silent with no path")
	check(Drone.make_stream().data.size() > 0, "the hum is synthesised")
	_teardown()


func test_insects_hush_and_come_back() -> void:
	await _setup()
	system._process(0.1)
	check_eq(system.insect_gain, 1.0, "insects before")
	system._on_hush(3.0)
	system._process(1.0)
	check_eq(system.insect_gain, 0.0, "silent during the hush")
	check(system._insects.volume_db < -60.0, "the bed is down")
	system._process(1.5)
	check_eq(system.insect_gain, 0.0, "still silent")
	system._process(1.0)
	check_eq(system.insect_gain, 1.0, "back after it")
	_teardown()


func test_footsteps_by_speed_and_surface() -> void:
	await _setup()
	var cues := []
	system.cue_played.connect(func(cue: StringName, _at: Vector3) -> void: cues.append(cue))
	player.global_position = _centre("living")
	system._process(0.1)
	cues.clear()
	system._process(0.1)
	check(cues.is_empty(), "a still player makes no steps")
	player.global_position += Vector3(1.0, 0.0, 0.0)
	system._process(0.1)
	check_eq(cues, [&"step_carpet"], "a moving player on carpet steps on carpet")
	var first: int = system._walk[player.name][2]
	player.global_position += Vector3(-1.0, 0.0, 0.0)
	system._process(0.1)
	check(system._walk[player.name][2] != first, "a different variant each step")
	_teardown()


func test_world_events_play_their_cues() -> void:
	await _setup()
	var cues := []
	system.cue_played.connect(func(cue: StringName, _at: Vector3) -> void: cues.append(cue))
	var night: Node = main.find_child("Night", true, false)
	for event: String in ["salt", "salt_burn", "photo", "ring", "match", "hatch", "refill"]:
		night.world_event.emit(event, Vector3.ZERO)
	var want := [&"salt_pour", &"salt_burn", &"shutter", &"salt_pour", &"match", &"hatch"]
	check_eq(cues, want, "cues")
	cues.clear()
	night.world_event.emit("seal", Vector3.ZERO)
	check_eq(cues, [&"tape"], "the tape first")
	system._process(0.2)
	check_eq(cues, [&"tape"], "the cabinet waits")
	system._process(0.3)
	check_eq(cues, [&"tape", &"cabinet_shut"], "then shuts")
	_teardown()


func test_the_smaller_room_wins() -> void:
	await _setup()
	system._process(0.0)
	var at := _centre("kitchen") + Vector3.UP
	var best: Area3D
	for area: Area3D in tree.get_nodes_in_group(&"room"):
		var shape: CollisionShape3D = area.get_child(0)
		var half: Vector3 = (shape.shape as BoxShape3D).size / 2.0
		var local := (at - shape.global_position).abs()
		var inside := local.x <= half.x and local.y <= half.y and local.z <= half.z
		if inside and (best == null or area.priority > best.priority):
			best = area
	check(best != null, "the kitchen has an area")
	check_eq(best.reverb_bus_name, &"ReverbTile", "a kitchen source gets ReverbTile")
	_teardown()


func _setup() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	main.solo()
	await tree.process_frame
	await tree.process_frame
	system = main.find_child("Audio", true, false)
	player = main.players.get_node("1")


func _teardown() -> void:
	main.free()


func _area(room: String) -> Area3D:
	for area: Area3D in tree.get_nodes_in_group(&"room"):
		if area.get_meta("room_id") == room:
			return area
	return null


## A point in `room` at head height above its floor.
func _centre(room: String) -> Vector3:
	var shape: Node3D = _area(room).get_child(0)
	return Vector3(shape.global_position.x, 0.1, shape.global_position.z)
