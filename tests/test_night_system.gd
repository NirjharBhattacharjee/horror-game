## The Night system in a solo game on the offline peer, played through its
## interactables with time moved by hand.
extends TestCase

const NIGHT := preload("res://scenes/systems/night.tscn")

var main: Node
var system: Node
var player: Player
var config: GameConfig


func test_graph_is_built_and_empty_on_the_flat_floor() -> void:
	await _setup()
	check(main.graph.rooms().size() > 0, "the house has rooms")
	check_eq(main.graph.room_at(player.global_position), "living", "spawned in the living room")
	var flat: Node = (load(main.FLAT) as PackedScene).instantiate()
	tree.root.add_child(flat)
	var graph := HouseGraph.from_scene(flat)
	check_eq(graph.rooms().size(), 0, "no rooms on the flat floor")
	check_eq(graph.room_at(Vector3.ZERO), "", "room_at finds nothing")
	flat.free()
	_teardown()


func test_props_at_every_marker() -> void:
	await _setup()
	var spots := _count(&"cabinet_spot")
	check(spots >= 6, "six or more cabinet spots")
	check_eq(system._cabinets.size(), spots, "a cabinet at every spot")
	var salt := 0
	for marker in tree.get_nodes_in_group(&"doorway"):
		salt += int(marker.get_meta("salt"))
	check_eq(system._lines.size(), salt, "a line at every salt doorway")
	check(system._props.get_node_or_null("SupplyCrate") != null, "the crate")
	var counts: Array = system.night.objectives.map(func(o: Dictionary) -> int: return o.need)
	check_eq(counts, [spots, salt, 10], "objectives: cabinets, salt doorways, indoor rooms")
	check(system.objectives_label.text.begins_with("Seal the cabinets  0/"), "HUD lists them")
	check(system.card.visible and system.card.text.begins_with("NIGHT 1"), "title card")
	check(not system.name_known(), "no name yet")
	_teardown()


func test_no_markers_spawns_nothing_and_still_runs() -> void:
	var bare := Node3D.new()
	tree.root.add_child(bare)
	var lone: Node = NIGHT.instantiate()
	tree.root.add_child(lone)
	lone.spawn_props(bare)
	check_eq(lone._cabinets.size() + lone._lines.size(), 0, "nothing spawned")
	check(lone._props.get_node_or_null("SupplyCrate") == null, "no crate")
	lone.start_night(1)
	lone._process(1.0)
	check_eq(lone.night.state, Night.State.LEAVING, "the night runs with nothing to do")
	lone.free()
	bare.free()


func test_prompts_say_why_they_refuse() -> void:
	await _setup()
	var line: Interactable = system._lines.values()[0]
	_reach(line)
	check_eq(line.prompt_text(player), "Out of salt", "no charges")
	line.interact(player)
	line.interact_hold(player, config.salt_time)
	check(system.salted().is_empty(), "nothing laid without salt")
	var crate: Interactable = system._props.get_node("SupplyCrate")
	_reach(crate)
	crate.interact(player)
	check_eq(player.salt_charges, config.salt_bag_charges, "the crate fills the bag")
	check_eq(crate.prompt_text(player), "Salt bag full", "full")
	_teardown()


func test_photo_cooldown_and_rooms_count_once() -> void:
	await _setup()
	var events := []
	system.world_event.connect(func(n: String, _at: Vector3) -> void: events.append(n))
	check_eq(system.take_photo(1), "", "a photo in the living room")
	check(system._flash.visible, "the flash lights up")
	check_eq(system.take_photo(1), "too soon", "inside photo_cooldown")
	system._process(config.photo_cooldown)
	check_eq(system.take_photo(1), "", "after the cooldown")
	check_eq(system.night.objectives[2].done, 1, "the same room counts once")
	check_eq(events, ["photo", "photo"], "world events")
	player.state = Player.State.DOWN
	check_eq(system.take_photo(1), "not free", "a downed player cannot")
	check_eq(system.take_photo(7), "no player", "an unknown peer cannot")
	_teardown()


func test_plays_night_one_to_won() -> void:
	await _setup()
	var events := []
	system.world_event.connect(func(n: String, _at: Vector3) -> void: events.append(n))
	var crate: Interactable = system._props.get_node("SupplyCrate")
	for cabinet: Interactable in system._cabinets.values():
		_reach(cabinet)
		cabinet.interact(player)
		cabinet.interact_hold(player, config.seal_time)
	check(system._cabinets.values().all(func(c: Node) -> bool: return c.sealed), "all sealed")
	for line: Interactable in system._lines.values():
		if player.salt_charges == 0:
			_reach(crate)
			crate.interact(player)
		_reach(line)
		line.interact(player)
		line.interact_hold(player, config.salt_time)
	check_eq(system.salted().size(), system._lines.size(), "every doorway salted")
	var snap: Dictionary = system.snapshot()
	for area: Area3D in tree.get_nodes_in_group(&"room"):
		if area.get_meta("indoor"):
			player.global_position = area.get_child(0).global_position
			system._process(config.photo_cooldown)
			check_eq(system.take_photo(1), "", "photo in %s" % area.get_meta("room_id"))
	check_eq(system.night.state, Night.State.LEAVING, "all done")
	check(system.objectives_label.text.ends_with("Gather at the entrance"), "HUD says gather")
	player.global_position = crate.global_position + Vector3(0, 0.2, 0)
	check_eq(main.graph.room_at(player.global_position), "entrance", "at the entrance")
	system._process(config.gather_time)
	check_eq(system.night.number, 2, "won, and night 2 follows")
	check(system.card.visible and system.card.text.begins_with("NIGHT 2"), "night 2's card")
	check(events.has("seal") and events.has("salt") and events.has("refill"), "events fired")

	# A peer joining mid-night gets the night as it was at `snap`.
	system.apply_snapshot(snap)
	check(system._cabinets.values().all(func(c: Node) -> bool: return c.sealed), "sealed")
	check(system._lines.values().all(func(l: Node) -> bool: return l.laid), "lines laid")
	check_eq(system.night.objectives[2].done, 0, "photo count")
	check_eq(system.night.state, Night.State.ACTIVE, "state")

	system.break_salt(system.salted()[0])
	check_eq(system.night.objectives[1].done, system._lines.size() - 1, "a burnt line counts down")
	check_eq(events.back(), "salt_burn", "and says so")
	_teardown()


func test_losing_restarts_the_night() -> void:
	await _setup()
	var cabinet: Interactable = system._cabinets.values()[0]
	_reach(cabinet)
	cabinet.interact(player)
	cabinet.interact_hold(player, config.seal_time)
	player.salt_charges = 2
	player.state = Player.State.POSSESSED
	system._process(0.1)
	check_eq(system.night.objectives[0].done, 1, "a possessed player still stands")
	player.set_controlled(true)
	player.state = Player.State.DOWN
	player.global_position += Vector3(0, 0, 3)
	system._process(0.1)
	check_eq(system.night.state, Night.State.ACTIVE, "a fresh night")
	check_eq(system.night.objectives[0].done, 0, "seals cleared")
	check(not cabinet.sealed, "the cabinet is open again")
	check_eq(player.state, Player.State.FREE, "the player stands")
	check_eq(player.salt_charges, 0, "and has no salt")
	check(not player.controlled, "and moves again")
	check_eq(main.graph.room_at(player.global_position), "living", "back at a spawn point")
	_teardown()


func test_late_joiner_snapshot() -> void:
	await _setup()
	var cabinets: Array = system._cabinets.values()
	system.seal(cabinets[0])
	system.seal(cabinets[1])
	var line: Node3D = system._lines.values()[0]
	system.lay_salt(line)
	var late: Node = NIGHT.instantiate()
	tree.root.add_child(late)
	late.config = config
	late.spawn_props(main.world)
	late.apply_snapshot(system.snapshot())
	var sealed: Array = late._cabinets.values().filter(func(c: Node) -> bool: return c.sealed)
	check_eq(sealed.size(), 2, "two cabinets sealed")
	check(late._cabinets[String(cabinets[0].name)].sealed, "the right ones")
	check(late._lines[line.doorway].laid, "the line is laid")
	check_eq(late._lines.values().filter(func(l: Node) -> bool: return l.laid).size(), 1, "only it")
	var done: Array = late.night.objectives.map(func(o: Dictionary) -> int: return o.done)
	check_eq(done, [2, 1, 0], "counts carried over")
	late.free()
	_teardown()


func test_plays_night_two_to_won_and_learns_the_name() -> void:
	await _setup()
	main._add_player(2)
	var rescuer: Player = main.players.get_node("2")
	var possession: Node = main.get_node("Systems/Possession")
	system.rng.seed = 3
	system.start_night(1)
	var syllables: Array = system.name_syllables.duplicate()
	system.start_night(2)
	check_eq(system.night.objectives.map(func(o: Dictionary) -> int: return o.need), [3], "3 clues")
	check_eq(system.night.dread, float(config.dread_starts[1]), "night 2's dread")
	check(system.card.text.begins_with("NIGHT 2"), "title card")
	check(system.objectives_label.text.ends_with("Name: _ · _ · _"), "HUD: nothing known")
	check_eq(system._clues.size(), _count(&"clue_spot"), "a clue at every spot")
	for index in 2:
		var clue: Interactable = system._clues[index]
		_reach(clue)
		clue.interact(player)
		clue.interact_hold(player, config.clue_read_time)
		check_eq(system.known[index], syllables[index], "clue %d gives its syllable" % index)
	check(
		system.card.text.ends_with("do not say it at the open hatch"), "the second clue's warning"
	)
	check(not system.name_known(), "two of three")
	possession.start(1)
	rescuer.global_position = player.global_position + Vector3(1, 0, 0)
	check_eq(possession.say_name(rescuer), "name unknown", "refused before the third clue")
	var last: Interactable = system._clues[2]
	var at := last.global_position
	rescuer.global_position = Vector3(at.x - 0.6, rescuer.global_position.y, at.z)  # facing it
	check_eq(rescuer.handle_request(2, last), "", "the third clue")
	check(system.name_known(), "the name is known")
	var shown := " · ".join(
		PackedStringArray(syllables.map(func(s: String) -> String: return s.to_upper()))
	)
	check(system.objectives_label.text.contains("Name: " + shown), "HUD shows the name")
	rescuer.global_position = player.global_position + Vector3(1, 0, 0)
	check_eq(possession.say_name(rescuer), "", "allowed after it")
	check_eq(player.state, Player.State.FREE, "named free")
	check_eq(system.night.state, Night.State.LEAVING, "all read")
	var entrance: Vector3 = (
		system._props.get_node("SupplyCrate").global_position + Vector3(0, 0.2, 0)
	)
	player.global_position = entrance
	rescuer.global_position = entrance
	system._process(config.gather_time)
	check_eq(system.night.number, 3, "night 2 won, and night 3 follows")
	check(system.card.text.begins_with("NIGHT 3"), "night 3's card")
	check(system.name_known(), "the name survives into night 3")
	system.start_night(2)
	check(not system.name_known(), "a restarted night 2 hides it again")
	_teardown()


## A solo game on the offline peer, with the Night system started.
func _setup() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	main.solo()
	await tree.process_frame
	await tree.process_frame
	system = main.find_child("Night", true, false)
	player = main.players.get_node("1")
	config = main.config


func _teardown() -> void:
	main.free()


func _count(group: StringName) -> int:
	return tree.get_nodes_in_group(group).size()


## Stands the player on `target`, well within reach.
func _reach(target: Node3D) -> void:
	player.global_position = target.global_position


func test_plays_night_three_to_the_ending() -> void:
	await _setup()
	main._add_player(2)
	var other: Player = main.players.get_node("2")
	var events := []
	system.world_event.connect(func(n: String, _at: Vector3) -> void: events.append(n))
	system.rng.seed = 5
	system.start_night(1)
	var cabinet: Node3D = system._cabinets.values()[0]
	system.seal(cabinet)
	system.start_night(2)
	check(system.sealed.has(String(cabinet.name)), "seals stay sealed into night 2")
	for index in 3:
		system.read_clue(index)
	system.start_night(3)
	var needs: Array = system.night.objectives.map(func(o: Dictionary) -> int: return o.need)
	check_eq(needs, [1, 5, 1, 1], "ring, five candles, hatch, speak")
	check_eq(system._candles.size(), _count(&"candle_spot"), "a candle at every spot")
	var candle: Interactable = system._candles.values()[0]
	_reach(candle)
	check_eq(candle.prompt_text(player), "A place for a candle", "locked before the ring")
	var crate: Interactable = system._props.get_node("SupplyCrate")
	_reach(crate)
	crate.interact(player)
	check_eq(player.candles, 5, "five candles from the crate")
	_reach(system._ring)
	system._ring.interact(player)
	system._ring.interact_hold(player, config.salt_time)
	check(system._ring.laid and system.night.done("ring"), "the ring is poured")
	check_eq(player.salt_charges, config.salt_bag_charges - 1, "for one charge")
	for each: Interactable in system._candles.values():
		_reach(each)
		each.interact(player)
		each.interact_hold(player, config.candle_light_time)
	check(system._candles.values().all(func(c: Node) -> bool: return c.lit), "all lit")
	check(candle._light.visible, "a lit candle is a light")
	check_eq(player.candles, 0, "every candle used")
	var hatch: Interactable = system._hatch
	var scare: Node3D = main.find_child("Occupant", true, false).scares["hatch"]
	check(is_zero_approx(scare.hinge.rotation.y), "the hatch is shut")
	player.global_position = hatch.global_position + Vector3(-1.0, -0.3, 0.0)
	hatch.interact(player)
	hatch.interact_hold(player, config.hatch_open_time)
	check(system.night.done("hatch"), "the hatch is open")
	var open_y := deg_to_rad(scare.open_degrees)
	check(is_equal_approx(scare.hinge.rotation.y, open_y), "the scare draws it open")
	scare._process(0.1)
	scare.reset()
	check(is_equal_approx(scare.hinge.rotation.y, open_y), "and it stays open")
	check(events.has("ring") and events.has("match") and events.has("hatch"), "events fired")

	var living := player.global_position
	other.global_position = living + Vector3(0, 0, 0.5)
	check_eq(main.graph.room_at(living), "living", "in the living room")
	system._speaking = {1: true, 2: true}
	system._process(config.rite_speak_time - 1.0)
	system._speaking.erase(2)
	system._process(0.1)
	system._speaking[2] = true
	system._process(1.0)
	check(not system.night.done("speak"), "a broken hold starts again")
	system._process(config.rite_speak_time)
	check(system.night.done("speak"), "spoken together")
	check_eq(system.night.state, Night.State.LEAVING, "now leave")
	var entrance: Vector3 = crate.global_position + Vector3(0, 0.2, 0)
	player.global_position = entrance
	other.global_position = entrance
	system._process(config.gather_time)
	check_eq(system.night.state, Night.State.WON, "the run is won")
	check(system.marked in [1, 2], "a player is marked")
	var texts := [
		system.ending_text(false, system.marked, 1), system.ending_text(false, system.marked, 2)
	]
	var marked_lines := texts.filter(
		func(t: String) -> bool: return t.ends_with(system.MARKED_LINE)
	)
	check_eq(marked_lines.size(), 1, "exactly one player gets the other last line")
	var name := "".join(PackedStringArray(system.name_syllables))
	check(texts[0].contains("Bond returned in full.") and texts[0].contains(name), "signed")
	check_eq(system.card.text, system.ending_text(false, system.marked, 1), "the host's ending")
	_teardown()


func test_walking_out_on_night_three_forfeits() -> void:
	await _setup()
	system.start_night(3)
	player.global_position = Vector3(5.0, 0.1, -3.0)
	check_eq(main.graph.room_at(player.global_position), "front_yard", "out the front door")
	system._process(config.gather_time)
	check_eq(system.night.state, Night.State.FORFEIT, "the bond is forfeited")
	check_eq(system.card.text, system.FORFEIT_TEXT, "the forfeit card")
	check_eq(system.marked, 0, "nobody is marked")
	_teardown()
