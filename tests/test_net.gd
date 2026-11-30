## Host and client as two Main scenes in one process, each with its own
## SceneMultiplayer and 3D world, talking ENet over loopback.
extends TestCase

const PORT := 17777
const MAX_FRAMES := 3000
const MAIN := preload("res://scripts/main.gd")

var host: Node
var client: Node


func test_solo_spawns_one_local_player_on_a_spawn_point() -> void:
	var main := _add_main("Solo")
	main.solo()
	await tree.process_frame
	check(main.playing and not main.menu.visible, "solo starts a game")
	check_eq(main.players.get_child_count(), 1, "one player")
	var player: Node3D = main.players.get_node("1")
	check(player.camera.current, "the local camera is current")
	check(not player.body.visible, "the local body is hidden from its own camera")
	var spawn: Node3D = main._spawn_points()[0]
	check(_flat_near(player.global_position, spawn.global_position), "at the first spawn point")
	main.show_menu("bye")
	check(main.menu.visible and main.message.text == "bye", "back at the menu with the message")
	await tree.process_frame
	check_eq(main.players.get_child_count(), 0, "players removed")
	check_eq(main.world.get_child_count(), 0, "world removed")
	main.get_parent().free()


func test_solo_skips_the_lobby() -> void:
	var main := _add_main("Solo")
	main.solo()
	await tree.process_frame
	await tree.process_frame
	check(not main.lobby and not main.lobby_panel.visible, "no lobby")
	check(main.get_node("Systems/Night").night != null, "night 1 started")
	check_eq(main.players.get_node("1").player_name, "Player 1", "default name")
	main.show_menu("")
	await tree.process_frame
	main.get_parent().free()


func test_clean_name() -> void:
	check_eq(MAIN.clean_name("  Ann\n\t ", "x"), "Ann", "trimmed, controls dropped")
	check_eq(MAIN.clean_name("abcdefghijklmnopqrstu", "x"), "abcdefghijklmnop", "cut to 16")
	check_eq(MAIN.clean_name(" \u0007 ", "Player 2"), "Player 2", "empty: the fallback")


func test_lobby_waits_for_start_and_names_reach_a_late_joiner() -> void:
	host = _add_main("Host")
	client = _add_main("Client")
	var late := _add_main("Late")
	host.name_edit.text = "Ann"
	client.name_edit.text = "  Bo\n"
	late.name_edit.text = ""
	host.host(PORT + 5)
	client.join("127.0.0.1", PORT + 5)
	await _until(func() -> bool: return _count(client) == 2 and client.lobby)
	var night: Node = host.get_node("Systems/Night")
	var client_night: Node = client.get_node("Systems/Night")
	for i in 5:
		await tree.process_frame
	check(host.lobby and client.lobby, "both in the lobby")
	check(night.night == null and client_night.night == null, "no night yet")
	check(host.start_button.visible and not client.start_button.visible, "only the host can start")
	var id := str(client.multiplayer.get_unique_id())
	check_eq(host.players.get_node(id).player_name, "Bo", "the host has the joiner's clean name")
	check_eq(client.players.get_node("1").player_name, "Ann", "the joiner has the host's name")
	check(
		client.lobby_list.text.contains("Ann") and client.lobby_list.text.contains("Bo"), "listed"
	)

	client.start_night()
	await tree.process_frame
	check(host.lobby, "a client can't start the night")
	host.start_night()
	await _until(func() -> bool: return client_night.night != null and not client.lobby)
	check(not host.lobby and not client.lobby, "lobby over everywhere")
	check_eq(night.night.number, 1, "night 1 on the host")
	check(client_night.night != null, "night 1 on the client")

	late.join("127.0.0.1", PORT + 5)
	await _until(func() -> bool: return _count(late) == 3 and late.get_node("Systems/Night").night)
	check(not late.lobby, "a late joiner skips the lobby")
	check(late.get_node("Systems/Night").night != null, "and lands in the running night")
	check_eq(late.players.get_node("1").player_name, "Ann", "late joiner sees the host's name")
	check_eq(late.players.get_node(id).player_name, "Bo", "and the first joiner's")
	var mine: Player = late.players.get_node(str(late.multiplayer.get_unique_id()))
	check_eq(mine.player_name, "Player 1", "an empty name gets the lowest unused default")
	check_eq(late.players.get_node("1").name_label.text, "Ann", "the name floats over the head")
	late.show_menu("")
	await tree.process_frame
	late.get_parent().free()
	await _free()


func test_lan_ipv4s_keeps_only_addresses_to_share() -> void:
	var got := MAIN.lan_ipv4s(
		[
			"127.0.0.1",
			"::1",
			"fe80::1",
			"::ffff:192.168.1.9",
			"169.254.3.4",
			"192.168.1.20",
			"100.101.102.103"
		]
	)
	check_eq(got, PackedStringArray(["192.168.1.20", "100.101.102.103"]), "shareable IPs")


func test_host_and_client_connect_and_sync() -> void:
	host = _add_main("Host")
	client = _add_main("Client")
	for main: Node in [host, client]:
		main.load_systems("res://tests/fixtures/systems")
	host.get_node("Systems/Alpha").data = {"sealed": [2, 5]}
	check_eq(host.host(PORT), OK, "host starts")
	check(not host.host_addresses.is_empty() or IP.get_local_addresses().size() <= 2, "host IPs")
	check_eq(client.join("127.0.0.1", PORT), OK, "client starts connecting")
	await _until(func() -> bool: return _count(host) == 2 and _count(client) == 2)
	check_eq(_count(host), 2, "host sees both players")
	check_eq(_count(client), 2, "client sees both players")
	check(client.playing and not client.menu.visible, "client is in the game")
	var id: int = client.multiplayer.get_unique_id()
	var mine: Node3D = client.players.get_node_or_null(str(id))
	var theirs: Node3D = client.players.get_node_or_null("1")
	if mine == null or theirs == null:
		failures.append("player nodes named by peer id")
		await _free()
		return
	check(mine.camera.current and not theirs.camera.current, "only the client's own camera")
	check(theirs.body.visible, "the host's body is visible to the client")
	check(not _flat_near(mine.position, theirs.position), "different spawn points")
	var alpha: Node = client.get_node("Systems/Alpha")
	await _until(func() -> bool: return alpha.applied > 0)
	check_eq(alpha.data, {"sealed": [2, 5]}, "the joiner got the host's snapshot")

	# State is the host's to set; the client sees it.
	var host_copy: Player = host.players.get_node(str(id))
	host_copy.state = Player.State.DOWN
	host_copy.salt_charges = 3
	await _until(func() -> bool: return mine.state == Player.State.DOWN and mine.salt_charges == 3)
	check_eq(mine.state, Player.State.DOWN, "state synced from the host")
	check_eq(mine.salt_charges, 3, "salt charges synced from the host")

	# The client moves and lights up; the host sees it.
	var target := mine.position + Vector3(0.4, 0, 0)
	mine.position = target
	mine.flashlight.visible = true
	var on_host: Node3D = host.players.get_node(str(id))
	await _until(
		func() -> bool: return _flat_near(on_host.position, target) and on_host.flashlight.visible
	)
	check(_flat_near(on_host.position, target), "position synced to the host")
	check(on_host.flashlight.visible, "flashlight synced to the host")

	# The host leaves: the client lands on the menu with a message.
	host.show_menu("")
	await _until(func() -> bool: return client.menu.visible)
	check(client.menu.visible and not client.playing, "client back at the menu")
	check(client.message.text.contains("host"), "client told why: %s" % client.message.text)
	await tree.process_frame
	check_eq(_count(client), 0, "client players cleared")
	await _free()


func test_third_player_sees_everyone_and_leaving_despawns() -> void:
	host = _add_main("Host")
	client = _add_main("Client")
	var late := _add_main("Late")
	host.host(PORT + 1)
	client.join("127.0.0.1", PORT + 1)
	await _until(func() -> bool: return _count(client) == 2)
	var lit: Node3D = client.players.get_node(str(client.multiplayer.get_unique_id()))
	lit.flashlight.visible = true
	late.join("127.0.0.1", PORT + 1)
	await _until(
		func() -> bool: return _count(host) == 3 and _count(client) == 3 and _count(late) == 3
	)
	check_eq([_count(host), _count(client), _count(late)], [3, 3, 3], "everyone sees 3 players")
	var lit_on_late: Node3D = late.players.get_node_or_null(str(lit.name))
	await _until(func() -> bool: return lit_on_late != null and lit_on_late.flashlight.visible)
	check(
		lit_on_late != null and lit_on_late.flashlight.visible,
		"a late joiner sees a lit flashlight"
	)
	client.show_menu("")
	await _until(func() -> bool: return _count(host) == 2 and _count(late) == 2)
	check_eq([_count(host), _count(late)], [2, 2], "the leaver is gone for the rest")
	check(host.playing and late.playing, "the others keep playing")
	late.show_menu("")
	await tree.process_frame
	late.get_parent().free()
	await _free()


func test_a_different_version_is_refused() -> void:
	host = _add_main("Host")
	client = _add_main("Client")
	host.version = "abc1234"
	client.version = "def5678"
	host.host(PORT + 3)
	client.join("127.0.0.1", PORT + 3)
	await _until(func() -> bool: return client.message.text.begins_with("Host runs"))
	check_eq(
		client.message.text,
		"Host runs a different version (host abc1234, you def5678). Both run git pull.",
		"client told why"
	)
	check(not client.playing, "client stays at the menu")
	await _until(func() -> bool: return host.multiplayer.get_peers().is_empty())
	check_eq(_count(host), 1, "no player spawned for the refused peer")
	check(host.playing, "the host keeps playing")
	client.version = host.version
	client.join("127.0.0.1", PORT + 3)
	await _until(func() -> bool: return _count(host) == 2)
	check_eq(_count(host), 2, "the same version joins")
	await _free()


func test_an_unknown_version_plays_with_a_warning() -> void:
	host = _add_main("Host")
	client = _add_main("Client")
	host.version = "abc1234"
	client.version = MAIN.UNKNOWN_VERSION
	host.host(PORT + 4)
	client.join("127.0.0.1", PORT + 4)
	await _until(func() -> bool: return _count(host) == 2 and client.playing)
	check_eq(_count(host), 2, "joined")
	check(client.version_warning != "" and host.version_warning != "", "both warned")
	await _free()


func test_build_id_reads_git() -> void:
	var root := "user://build_id_test"
	DirAccess.make_dir_recursive_absolute(root + "/.git/refs/heads")
	DirAccess.remove_absolute(root + "/.git/refs/heads/main")
	_write(root + "/.git/HEAD", "0123456789abcdef0123456789abcdef01234567\n")
	check_eq(MAIN.build_id(root), "0123456", "detached HEAD")
	_write(root + "/.git/HEAD", "ref: refs/heads/main\n")
	_write(
		root + "/.git/packed-refs",
		"# pack\r\nfedcba9876543210fedcba9876543210fedcba98 refs/heads/main\r\n"
	)
	check_eq(MAIN.build_id(root), "fedcba9", "packed ref")
	_write(root + "/.git/refs/heads/main", "1111111222222233333334444444555555566666\n")
	check_eq(MAIN.build_id(root), "1111111", "loose ref wins")
	var fallback := str(ProjectSettings.get_setting("application/config/version", ""))
	check_eq(
		MAIN.build_id("user://no_such_dir"),
		fallback if fallback else "unknown",
		"no git: the project version"
	)


func test_failed_join_returns_to_menu() -> void:
	client = _add_main("Client")
	check_eq(client.join("  ", PORT), ERR_INVALID_PARAMETER, "empty IP refused")
	check(client.message.text != "", "empty IP explained")
	# Nobody hosts on PORT + 2: the join gives up after join_timeout.
	check_eq(client.join("127.0.0.1", PORT + 2), OK, "join starts")
	client._process(client.config.join_timeout - 0.1)
	check(client.message.text.begins_with("Connecting"), "still trying just before the timeout")
	client._process(0.2)
	check(
		client.message.text.begins_with("Couldn't reach 127.0.0.1:%d" % (PORT + 2)),
		client.message.text
	)
	check(client.multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "the peer is closed")
	client.get_parent().free()


func _add_main(name: String) -> Node:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = name
	# Its own 3D world, so each peer's physics is separate as on two machines.
	var view := SubViewport.new()
	view.own_world_3d = true
	view.name = name + "View"
	tree.set_multiplayer(SceneMultiplayer.new(), "/root/%s/%s" % [view.name, name])
	view.add_child(main)
	tree.root.add_child(view)
	return main


func _write(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func _count(main: Node) -> int:
	var live := 0
	for child in main.players.get_children():
		if not child.is_queued_for_deletion():
			live += 1
	return live


## Same spot across the floor; gravity may settle y.
func _flat_near(a: Vector3, b: Vector3) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < 0.05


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
