## The Possession system in a solo game on the offline peer: player 1 is local
## (its body moves), player 2 is a second crew member placed by hand.
extends TestCase

var main: Node
var system: Node
var victim: Player
var rescuer: Player


func test_start_lifts_the_victim_and_only_one_runs() -> void:
	await _setup(true)
	var floor_y := victim.global_position.y
	check(system.start(1), "started")
	check_eq(victim.state, Player.State.POSSESSED, "possessed")
	check(victim.controlled, "the victim lost control")
	_settle()
	check(victim.global_position.y > floor_y + 0.5, "risen towards the ceiling")
	check(not system.start(2), "only one at a time")
	await tree.process_frame
	await tree.process_frame
	check(system.hud.visible, "the rescue bar shows")
	await _teardown()


func test_scream_takes_follow_each_other_over_the_low_loop() -> void:
	await _setup(true)
	system.start(1)
	system._process(0.1)
	var low: Node = system._low
	check(low != null and low.stream.resource_path.ends_with("scream_low.wav"), "the low loop")
	var take: Node = system._take
	check(take != null and take.name.begins_with("scream"), "a take over it")
	for i in 5:
		var before: String = system._take.stream.resource_path
		system._take.finished.emit()
		system._process(0.1)
		check(system._take != take, "a new take when one ends")
		check(system._take.stream.resource_path != before, "never the same take twice running")
		take = system._take
	check_eq(system._low, low, "the low loop keeps going")
	system.possession.salt()
	check(system._take == null and system._low == null, "stopped when it ends")
	await tree.process_frame
	check(not is_instance_valid(low) and not is_instance_valid(take), "freed")
	await _teardown()


func test_drag_free() -> void:
	await _setup(true)
	system.start(1)
	_settle()
	var occupant := _stub(
		"Occupant", "var ended := []\nfunc possession_ended(how):\n\tended.append(how)"
	)
	check_eq(rescuer.handle_request(2, _handle()), "", "the rescuer grabs on")
	check(system.draggers.has(2), "counted as a dragger")
	system._process(system.config.drag_down_time)
	check_eq(victim.state, Player.State.FREE, "dragged free")
	check(not victim.controlled, "control back")
	check(system.possession == null, "possession over")
	check_eq(occupant.ended, [&"dragged"], "the Occupant was told")
	await _teardown()


func test_salt_free_costs_a_charge() -> void:
	await _setup(true)
	rescuer.salt_charges = 2
	system.start(1)
	check_eq(rescuer.handle_request(2, _handle()), "", "salt thrown")
	check_eq(rescuer.salt_charges, 1, "one charge spent")
	check_eq(victim.state, Player.State.FREE, "salted free")
	await _teardown()


func test_timeout_downs_and_a_hold_revives() -> void:
	await _setup(true)
	var floor_y := victim.global_position.y
	system.start(1)
	_settle()
	system._process(system.config.possession_time_limit)
	check_eq(victim.state, Player.State.DOWN, "down at the time limit")
	check(victim.controlled, "a downed player cannot walk")
	_settle()
	check(victim.global_position.y < floor_y + 0.3, "lying on the floor")
	check_eq(_handle().hold_time(), system.config.revive_time, "revive is a revive_time hold")
	check_eq(rescuer.handle_request(2, _handle()), "", "revived")
	check_eq(victim.state, Player.State.FREE, "standing again")
	check(not victim.controlled, "control back")
	await _teardown()


func test_solo_struggle_wakes_at_a_spawn_point() -> void:
	await _setup(false)
	system.start(1)
	_settle()
	for i in 100:
		system.struggle(1)
	check_eq(victim.state, Player.State.FREE, "struggled free alone")
	var at := victim.global_position
	var points: Array = main._spawn_points()
	check(points.any(func(p: Node3D) -> bool: return p.global_position == at), "at a spawn")
	await _teardown()


func test_solo_timeout_wakes_at_a_spawn_point() -> void:
	await _setup(false)
	system.start(1)
	_settle()
	system._process(system.config.possession_time_limit)
	check_eq(victim.state, Player.State.FREE, "nobody to revive them, so not down")
	check(not victim.controlled, "control back")
	var at := victim.global_position
	var points: Array = main._spawn_points()
	check(points.any(func(p: Node3D) -> bool: return p.global_position == at), "at a spawn")
	await _teardown()


func test_victim_leaving_ends_it() -> void:
	await _setup(true)
	var occupant := _stub(
		"Occupant", "var ended := []\nfunc possession_ended(how):\n\tended.append(how)"
	)
	system.start(2)
	main.players.remove_child(rescuer)
	rescuer.free()
	system._process(0.1)
	check(system.possession == null, "possession over")
	check_eq(system.victim_id, 0, "nobody possessed")
	check_eq(occupant.ended, [&"left"], "the Occupant was told")
	await _teardown()


func test_cancel_drops_it_without_an_outcome() -> void:
	await _setup(true)
	var occupant := _stub(
		"Occupant", "var ended := []\nfunc possession_ended(how):\n\tended.append(how)"
	)
	system.start(1)
	system.cancel()
	check(system.possession == null, "possession over")
	check_eq(system.victim_id, 0, "nobody possessed")
	check(not victim.controlled, "control back")
	check_eq(occupant.ended, [], "no outcome for the Occupant")
	await _teardown()


func test_a_fling_lands_inside_the_house() -> void:
	await _setup(false)
	# Front bedroom, against the bay window: below its sill a chest-high ray finds no pane.
	victim.global_position = Vector3(2.0, 0.05, 0.4)
	await tree.physics_frame
	var graph := HouseGraph.from_scene(main.world)
	system.rng.seed = 7
	for i in 40:
		var at: Vector3 = system._fling_point(victim)
		var room := graph.room_at(at + Vector3.UP * 0.5)
		check(room in ["room1", "entrance"], "fling %d lands in %s at %s" % [i, room, at])
		check(at.distance_to(victim.global_position) <= system.fling_distance + 0.1, "in range")
	await _teardown()


func test_a_body_lands_on_the_floor_not_on_a_prop() -> void:
	await _setup(false)
	var floor_at: Vector3 = system._floor(victim, victim.global_position)
	var prop := Interactable.new()  # a cabinet or crate where the body comes down
	main.world.add_child(prop)
	prop.global_position = floor_at
	await tree.physics_frame
	check_eq(system._floor(victim, victim.global_position), floor_at, "under the prop")
	prop.free()
	await _teardown()


func test_a_refused_name_tells_the_speaker() -> void:
	await _setup(true)
	system.start(2)
	system._say_name.rpc_id(1)
	check_eq(system.hint.text, system.REFUSALS["name unknown"], "the reason shows")
	check(system._refusal_left > 0.0, "for a while")
	await _teardown()


func test_struggle_is_capped_with_a_teammate() -> void:
	await _setup(true)
	system.start(1)
	for i in 100:
		system.struggle(1)
	check_eq(victim.state, Player.State.POSSESSED, "still possessed")
	check_eq(system.possession.progress, system.config.struggle_cap, "at the cap")
	await _teardown()


func test_the_name_needs_night_and_the_cooldown() -> void:
	await _setup(true)
	system.start(1)
	check_eq(system.say_name(rescuer), "name unknown", "no Night, no name")
	_stub("Night", "func name_known():\n\treturn true")
	rescuer.global_position = victim.global_position + Vector3(20, 0, 0)
	check_eq(system.say_name(rescuer), "too far", "out of name_range")
	rescuer.global_position = victim.global_position + Vector3(1, 0, 0)
	check_eq(system.say_name(rescuer), "", "named")
	check_eq(victim.state, Player.State.FREE, "named free")
	system.start(1)
	check_eq(system.say_name(rescuer), "cooldown", "the crew must wait")
	system._process(system.config.name_cooldown)
	rescuer.global_position = victim.global_position + Vector3(1, 0, 0)
	check_eq(system.say_name(rescuer), "", "allowed again")
	await _teardown()


func test_the_victim_view_follows_state_and_leaves_the_body_alone() -> void:
	await _setup(false)
	var cam := victim.camera
	system.start(1)
	var at := victim.global_position
	var head := victim.head.transform
	system._process(system.fx_fade)
	check(system.vignette.visible and system.vignette.modulate.a > 0.0, "red edges")
	check(cam.rotation.x < -1.0, "looking down")
	check(cam.position != Vector3.ZERO, "shaking")
	check(system.hud.visible and system.hint.text == "Mash E to struggle", "solo prompt")
	system._fling(1, at)
	check_eq(system._jolt_left, system.jolt, "a fling jolts")
	system._process(0.01)
	check(absf(cam.position.y) <= system.shake_max, "the jolt never lifts the view")
	victim.pin_to(at)
	system.possession.salt()
	system._process(0.01)
	check_eq(cam.transform, Transform3D.IDENTITY, "level at once on release")
	check(system.vignette.visible, "edges still fading")
	cam.rotation.x = 0.3  # someone else owns the camera now
	system._process(system.fx_fade)
	check(not system.vignette.visible, "edges gone")
	check(cam.rotation.x > 0.2, "reset only once")
	check_eq(victim.global_position, at, "the body never moved")
	check_eq(victim.head.transform, head, "nor the synced head")
	await _teardown()


func test_reduce_shake_keeps_only_the_look_down_and_edges() -> void:
	await _setup(false)
	Settings.reduce_shake = true
	system.start(1)
	system._process(system.fx_fade)
	var cam := victim.camera
	check(system.vignette.visible, "red edges stay")
	check(cam.rotation.x < -1.0, "still looking down")
	check_eq(cam.rotation.z, 0.0, "no roll")
	check_eq(cam.position, Vector3.ZERO, "no shake")
	Settings.reduce_shake = false
	await _teardown()


func test_teammates_see_the_body_jitter_in_place() -> void:
	await _setup(true)
	system.start(2)
	var at := rescuer.global_position
	system._process(0.1)
	check(rescuer.body.position.x != 0.0 or rescuer.body.position.z != 0.0, "jitters")
	check_eq(rescuer.global_position, at, "the body stays put")
	check_eq(victim.camera.transform, Transform3D.IDENTITY, "not my view")
	system.cancel()
	rescuer.state = Player.State.FREE  # as the night's restart does
	system._process(0.1)
	check_eq(Vector2(rescuer.body.position.x, rescuer.body.position.z), Vector2.ZERO, "still")
	await _teardown()


## A solo game in the house; with `crew`, player 2 stands next to player 1.
func _setup(crew: bool) -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	main.solo()
	await tree.process_frame
	system = main.get_node("Systems/Possession")
	victim = main.players.get_node("1")
	if crew:
		main._add_player(2)
		rescuer = main.players.get_node("2")
		rescuer.global_position = victim.global_position + Vector3(0.8, 0, 0)
	await tree.process_frame
	await tree.physics_frame


## Steps the local victim's body until it reaches its pin.
func _settle() -> void:
	for i in 20:
		victim._physics_process(0.5)


func _handle() -> Interactable:
	return victim.get_node("Rescue")


## A stand-in sibling system named `name` with `source` as its body.
func _stub(name: String, source: String) -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\n" + source + "\n"
	script.reload()
	var real: Node = main.systems_root.get_node_or_null(name)
	if real:
		real.free()  # the stub stands in for it
	var node := Node.new()
	node.set_script(script)
	node.name = name
	main.systems_root.add_child(node)
	return node


func _teardown() -> void:
	main.show_menu("")
	await tree.process_frame
	main.free()
