## End to end: a host and a client over loopback ENet, each a full Main with the
## real house and every system, play all three nights through the real request
## paths (interact -> request_use RPC -> handle_request, photo, speak and name
## RPCs). Time that matters to the rules moves with the host systems' _process(delta).
extends TestCase

## The first port tried; the next ones are tried while busy (panes run the suite at once).
const PORT := 17790
const PORT_TRIES := 20
const MAX_FRAMES := 300

var host: Node
var client: Node
var config: GameConfig
var h_night: Node
var c_night: Node
var h_poss: Node
var c_poss: Node
var cid := 0


func test_two_players_play_all_three_nights() -> void:
	if not await _connect():
		await _free()
		return
	var me: Player = _me(host)
	var you: Player = _me(client)
	var you_on_host: Player = host.players.get_node(str(cid))
	await _until(func() -> bool: return c_night.card.text.begins_with("NIGHT 1"))
	check(c_night.card.visible, "the client sees night 1's card")

	# Night 1: the client seals, both salt, both photograph.
	for cabinet: Interactable in h_night._cabinets.values():
		await _use(client, _twin(client, cabinet))
	await _until(func() -> bool: return h_night.sealed.size() == h_night._cabinets.size())
	check_eq(h_night.sealed.size(), h_night._cabinets.size(), "the client sealed every cabinet")
	await _until(func() -> bool: return c_night.sealed.size() == h_night._cabinets.size())
	check(_twin(client, h_night._cabinets.values()[0]).sealed, "the client sees the tape")
	var crate: Interactable = h_night._props.get_node("SupplyCrate")
	await _use(client, _twin(client, crate))
	await _until(func() -> bool: return you.salt_charges == config.salt_bag_charges)
	check_eq(you.salt_charges, config.salt_bag_charges, "the client's salt bag synced")
	var lines: Array = h_night._lines.values()
	await _use(client, _twin(client, lines[0]))
	await _until(func() -> bool: return h_night.salted().has(lines[0].doorway))
	check(h_night.salted().has(lines[0].doorway), "the client salted a doorway")
	for line: Interactable in lines.slice(1):
		if me.salt_charges == 0:
			await _use(host, crate)
		await _use(host, line)
	check_eq(h_night.salted().size(), lines.size(), "every doorway salted")
	var rooms: Array = tree.get_nodes_in_group(&"room").filter(
		func(a: Node) -> bool: return host.world.is_ancestor_of(a) and a.get_meta("indoor")
	)
	for i in rooms.size():
		var main: Node = client if i % 2 == 0 else host
		await _go(main, rooms[i].get_child(0).global_position)
		var night: Node = c_night if main == client else h_night
		night._request_photo.rpc_id(1)
		await _until(func() -> bool: return h_night.photographed.size() == i + 1)
		h_night._process(config.photo_cooldown)
	check_eq(h_night.photographed.size(), rooms.size(), "every room photographed by both")
	check_eq(h_night.night.state, Night.State.LEAVING, "night 1 done")
	await _until(func() -> bool: return c_night.night.state == Night.State.LEAVING)
	check(c_night.objectives_label.text.ends_with(h_night.LEAVE_TEXT), "the client is told")
	await _gather(crate)
	await _until(func() -> bool: return c_night.night.number == 2)
	check_eq(h_night.night.number, 2, "night 1 won")
	check(c_night.card.text.begins_with("NIGHT 2"), "the client sees night 2's card")

	# Night 2: two clues, a possession the name cannot free yet, the third, the name.
	var syllables: Array = h_night.name_syllables
	await _use(client, _twin(client, h_night._clues[0]))
	await _use(host, h_night._clues[1])
	await _until(func() -> bool: return c_night.known[1] != "")
	check_eq(c_night.known.slice(0, 2), syllables.slice(0, 2), "both peers know two syllables")
	check(c_night.card.text.ends_with("open hatch"), "the client read the second notes")
	check(h_poss.start(cid), "the client is possessed")
	await _until(
		func() -> bool:
			return (
				you.controlled and c_poss.victim_id == cid and you.state == Player.State.POSSESSED
			)
	)
	check(you.controlled, "the client's body is taken")
	check_eq(you.state, Player.State.POSSESSED, "the client sees its state")
	h_poss._say_name.rpc_id(1)
	await _until(func() -> bool: return h_poss.hint.text != "")
	check_eq(h_poss.hint.text, h_poss.REFUSALS["name unknown"], "refused before the third clue")
	await _use(host, h_night._clues[2])
	check(h_night.name_known(), "the host knows the name")
	var below := you_on_host.global_position
	await _go(host, Vector3(below.x + 1.0, me.global_position.y, below.z))
	h_poss._say_name.rpc_id(1)
	await _until(func() -> bool: return not you.controlled and you.state == Player.State.FREE)
	check(not you.controlled and c_poss.victim_id == 0, "the name frees the client")
	check_eq(you.state, Player.State.FREE, "and they stand")
	check(c_night.name_known(), "the client knows the name")
	await _until(func() -> bool: return c_night.night.state == Night.State.LEAVING)
	await _gather(crate)
	await _until(func() -> bool: return c_night.night.number == 3)
	check_eq(h_night.night.number, 3, "night 2 won")

	# Night 3: candles from the crate, the ring, the candles, the hatch, the name together.
	await _use(host, crate)
	await _use(client, _twin(client, crate))
	await _until(func() -> bool: return you.candles == h_night._candles.size())
	check_eq(you.candles, h_night._candles.size(), "the client took the candles")
	await _use(client, _twin(client, h_night._ring))
	await _until(func() -> bool: return h_night.night.done("ring"))
	check(h_night.night.done("ring"), "the client poured the ring")
	var candles: Array = h_night._candles.values()
	for i in candles.size():
		var main: Node = client if i < 2 else host
		await _use(main, _twin(main, candles[i]))
		await _until(func() -> bool: return h_night.lit.size() == i + 1)
	check_eq(h_night.lit.size(), candles.size(), "both lit the candles")
	await _use(host, h_night._hatch)
	check(h_night.night.done("hatch"), "the host opened the hatch")
	await _until(func() -> bool: return c_night.night.done("hatch"))
	check(_twin(client, h_night._hatch).open, "the client sees it open")
	var living := me.global_position
	await _go(client, living + Vector3(0, 0, 0.5))
	check_eq(host.graph.room_at(you_on_host.global_position), "living", "both in the living room")
	c_night._set_speaking.rpc_id(1, true)
	h_night._set_speaking.rpc_id(1, true)
	await _until(func() -> bool: return h_night._speaking.size() == 2)
	check_eq(h_night._speaking.keys().size(), 2, "both hold speak")
	h_night._process(config.rite_speak_time)
	check(h_night.night.done("speak"), "spoken together")
	c_night._set_speaking.rpc_id(1, false)
	h_night._set_speaking.rpc_id(1, false)
	await _gather(crate)
	check_eq(h_night.night.state, Night.State.WON, "the run is won")
	var want: String = h_night.ending_text(false, h_night.marked, cid)
	await _until(func() -> bool: return c_night.card.text == want)
	check_eq(c_night.card.text, want, "the client's end card")
	check(want.contains("".join(PackedStringArray(syllables))), "signed with the name")
	c_night._process(c_night.end_time)
	check(client.menu.visible and client.message.text == want, "the client leaves after it")
	h_night._process(h_night.end_time + h_night.host_linger)
	check(host.menu.visible, "then the host")
	await _free()


func test_two_players_walk_out_on_night_three() -> void:
	if not await _connect():
		await _free()
		return
	h_night.start_night(3)
	await _until(func() -> bool: return c_night.card.text.begins_with("NIGHT 3"))
	var yard := Vector3(5.0, 0.1, -3.0)
	await _go(host, yard)
	await _go(client, yard + Vector3(0, 0, 0.6))
	check_eq(host.graph.room_at(_me(host).global_position), "front_yard", "out the front door")
	h_night._process(config.gather_time)
	check_eq(h_night.night.state, Night.State.FORFEIT, "forfeited")
	await _until(func() -> bool: return c_night.card.text == h_night.FORFEIT_TEXT)
	check_eq(c_night.card.text, h_night.FORFEIT_TEXT, "the client's forfeit card")
	await _free()


## Hosts on the first free port from PORT, joins, starts night 1 from the lobby,
## and waits for the client's night.
func _connect() -> bool:
	host = _add_main("Host")
	client = _add_main("Client")
	config = host.config
	var port := PORT
	while port < PORT + PORT_TRIES and host.host(port) != OK:
		port += 1
	check(port < PORT + PORT_TRIES, "host starts")
	check_eq(client.join("127.0.0.1", port), OK, "client joins")
	await _until(func() -> bool: return _count(host) == 2 and _count(client) == 2)
	_system(host, "Night").rng.seed = 7
	host.start_night()
	await _until(
		func() -> bool:
			return (
				_count(client) == 2
				and _system(client, "Night") != null
				and _system(client, "Night").night != null
			)
	)
	if _count(client) != 2 or _system(client, "Night").night == null:
		failures.append("the client never got into the game")
		return false
	cid = client.multiplayer.get_unique_id()
	h_night = _system(host, "Night")
	c_night = _system(client, "Night")
	h_poss = _system(host, "Possession")
	c_poss = _system(client, "Possession")
	return true


## `main`'s own player walks to `target` (its copy on `main`) and uses it as a
## player would: press, hold for its time, the request goes to the host.
func _use(main: Node, target: Interactable) -> void:
	var at := target.global_position
	if target.name == "Hatch":
		at += Vector3(-1.0, -0.3, 0.0)
	elif target.name == "SupplyCrate":
		at.z += 0.8 if main == client else -0.8  # beside it, not on each other's heads
	elif target.get("index") == 2:
		at = Vector3(at.x - 0.6, _me(main).global_position.y, at.z)  # facing the wall
	await _go(main, at)
	var me := _me(main)
	if not target.can_use(me):
		failures.append("%s refuses %s: %s" % [target.name, main.name, target.prompt_text(me)])
		return
	target.interact(me)
	target.interact_hold(me, target.hold_time())
	target.interact_release(me)
	await _frames(4)


## Puts `main`'s own player at `at` and waits until the host sees it there.
func _go(main: Node, at: Vector3) -> void:
	var me := _me(main)
	me.global_position = at
	me.velocity = Vector3.ZERO
	await _frames(6)
	var on_host: Node3D = host.players.get_node(str(me.name))
	await _until(
		func() -> bool: return on_host.global_position.distance_to(me.global_position) < 0.05
	)


## Both stand at the entrance and the host's night counts the gather.
func _gather(crate: Node3D) -> void:
	var entrance := crate.global_position + Vector3(0, 0.2, 0)
	await _go(host, entrance)
	await _go(client, entrance + Vector3(0.4, 0, 0))
	h_night._process(config.gather_time)


func _me(main: Node) -> Player:
	return main.players.get_node(str(main.multiplayer.get_unique_id()))


## `main`'s copy of the host's node `node`.
func _twin(main: Node, node: Node) -> Node:
	return main.get_node(host.get_path_to(node))


func _system(main: Node, system: String) -> Node:
	return main.get_node_or_null("Systems/" + system)


func _add_main(name: String) -> Node:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = name
	var view := SubViewport.new()
	view.own_world_3d = true
	view.name = name + "View"
	tree.set_multiplayer(SceneMultiplayer.new(), "/root/%s/%s" % [view.name, name])
	view.add_child(main)
	tree.root.add_child(view)
	return main


func _count(main: Node) -> int:
	return (
		main
		. players
		. get_children()
		. filter(func(p: Node) -> bool: return not p.is_queued_for_deletion())
		. size()
	)


func _flat_near(a: Vector3, b: Vector3) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < 0.1


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _until(done: Callable) -> void:
	for i in MAX_FRAMES:
		if done.call():
			return
		await tree.process_frame


func _free() -> void:
	for main: Node in [client, host]:
		if is_instance_valid(main):
			main.show_menu("")
	await tree.process_frame
	for main: Node in [client, host]:
		if is_instance_valid(main):
			main.get_parent().free()
