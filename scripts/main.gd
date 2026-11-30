## The one scene: main menu, world and players. Host, Join or Solo starts a game
## with ENet high-level multiplayer (host = server, peer id 1). The world is
## res://scenes/house.tscn when it exists, else a flat floor; players spawn at
## the world's nodes in group `spawn`. Esc opens the pause menu. Leaving, a
## failed join or losing the host returns to the main menu with a message.
## This is the world root: each game start adds every scene in SYSTEMS_DIR under
## `Systems`, sorted by file name, and the menu frees them. Systems find each
## other as siblings (`get_node_or_null("../Night")`). A joiner asks the host for
## each system's `snapshot()` and passes it to that system's `apply_snapshot`.
## Before either side counts as connected, host and joiner swap `version` (the
## git commit, or the project version without .git) and a mismatch is refused.
## An "unknown" id on either side cannot be checked, so it plays, with a warning.
extends Node

const SYSTEMS_DIR := "res://scenes/systems"
## What `build_id` returns when it finds neither git nor a project version.
const UNKNOWN_VERSION := "unknown"

const HOUSE := "res://scenes/house.tscn"
const FLAT := "res://scenes/flat.tscn"
const PLAYER := preload("res://scenes/player.tscn")

@export var config: GameConfig

## True from the start of a game (solo, hosting, or joined) until back at the menu.
var playing := false
## The host's IPv4 addresses, shown so friends know what to type.
var host_addresses := PackedStringArray()

## This build's id, swapped with every peer on connect: only equal ids play together.
var version := build_id("res://")
## Shown under the player count when a peer's version could not be checked.
var version_warning := ""

## The house's rooms and doorways, built in `_start()`. Empty on the flat floor.
var graph := HouseGraph.new()
## The system nodes, in load order.
var systems: Array[Node] = []

## "ip:port" of the last join, and seconds left before giving up on it.
var _joining := ""
var _join_left := 0.0

@onready var world: Node3D = $World
@onready var players: Node3D = $Players
@onready var systems_root: Node = $Systems
@onready var spawner: MultiplayerSpawner = $PlayerSpawner
@onready var menu: Control = $UI/Menu
@onready var message: Label = $UI/Menu/Center/Box/Message
@onready var address: LineEdit = $UI/Menu/Center/Box/Address
@onready var port: SpinBox = $UI/Menu/Center/Box/PortRow/Port
@onready var pause_menu: Control = $UI/Pause
@onready var fullscreen_button: Button = $UI/Pause/Center/Box/Fullscreen
@onready var info: Label = $UI/Info


func _enter_tree() -> void:
	var problems: PackedStringArray = config.validate() if config else ["Main.config is not set"]
	for problem in problems:
		push_error("GameConfig: %s" % problem)
	if not problems.is_empty():
		get_tree().quit(1)


func _ready() -> void:
	spawner.spawn_function = _spawn_player
	port.value = config.default_port
	var box := $UI/Menu/Center/Box
	box.get_node("Host").pressed.connect(func() -> void: host(int(port.value)))
	box.get_node("Join").pressed.connect(func() -> void: join(address.text, int(port.value)))
	address.text_submitted.connect(func(text: String) -> void: join(text, int(port.value)))
	box.get_node("Solo").pressed.connect(solo)
	box.get_node("Quit").pressed.connect(quit)
	var pause_box := $UI/Pause/Center/Box
	pause_box.get_node("Resume").pressed.connect(resume)
	fullscreen_button.pressed.connect(toggle_fullscreen)
	pause_box.get_node("Leave").pressed.connect(show_menu.bind(""))
	pause_box.get_node("Quit").pressed.connect(quit)
	var api := multiplayer as SceneMultiplayer
	api.auth_callback = _on_auth
	api.auth_timeout = config.join_timeout
	api.peer_authenticating.connect(
		func(id: int) -> void: api.send_auth(id, version.to_utf8_buffer())
	)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_start)
	multiplayer.connection_failed.connect(func() -> void: show_menu(_unreachable()))
	multiplayer.server_disconnected.connect(
		func() -> void: show_menu("The host left or the connection dropped.")
	)
	show_menu("")


## The IPv4 addresses worth telling a friend: no loopback, no link-local.
static func lan_ipv4s(addresses: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for ip in addresses:
		if ip.contains(":") or not ip.is_valid_ip_address():
			continue
		if not ip.begins_with("127.") and not ip.begins_with("169.254."):
			out.append(ip)
	return out


## The short commit of the git checkout at `root` (detached, a ref file, packed-refs,
## or a worktree's `.git` file), else the project version, else "unknown".
static func build_id(root: String) -> String:
	var git := root.path_join(".git")
	if FileAccess.file_exists(git):
		git = FileAccess.get_file_as_string(git).trim_prefix("gitdir:").strip_edges()
		if git.is_relative_path():
			git = root.path_join(git)
	var common := git
	if FileAccess.file_exists(git.path_join("commondir")):
		var rel := FileAccess.get_file_as_string(git.path_join("commondir")).strip_edges()
		common = git.path_join(rel).simplify_path()
	var sha := FileAccess.get_file_as_string(git.path_join("HEAD")).strip_edges()
	if sha.begins_with("ref:"):
		var ref := sha.trim_prefix("ref:").strip_edges()
		sha = FileAccess.get_file_as_string(common.path_join(ref)).strip_edges()
		for line in FileAccess.get_file_as_string(common.path_join("packed-refs")).split("\n"):
			line = line.strip_edges()
			if sha.is_empty() and line.ends_with(" " + ref):
				sha = line.get_slice(" ", 0)
	if sha.length() >= 7 and sha.is_valid_hex_number():
		return sha.left(7)
	var fallback := str(ProjectSettings.get_setting("application/config/version", ""))
	return fallback if fallback else UNKNOWN_VERSION


## The scene files among `files`, sorted. Exported builds list "x.tscn.remap".
static func scene_files(files: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for file in files:
		file = file.trim_suffix(".remap")
		if file.get_extension() in ["tscn", "scn"]:
			out.append(file)
	out.sort()
	return out


## Adds every scene in `dir` under `Systems` and to `systems`. A missing dir adds none.
func load_systems(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in scene_files(DirAccess.get_files_at(dir)):
		var system := (load(dir.path_join(file)) as PackedScene).instantiate()
		systems_root.add_child(system)
		systems.append(system)


## Starts a server on `on_port` and enters the game as player 1.
func host(on_port: int) -> Error:
	_close_peer()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(on_port, config.max_players - 1)
	if err != OK:
		show_menu(
			"Could not host on port %d (%s). Is a game already open?" % [on_port, error_string(err)]
		)
		return err
	multiplayer.multiplayer_peer = peer
	host_addresses = lan_ipv4s(IP.get_local_addresses())
	_start()
	return OK


## Connects to a host. The game starts once connected (`connected_to_server`).
func join(ip: String, on_port: int) -> Error:
	_close_peer()
	ip = ip.strip_edges()
	if ip.is_empty():
		show_menu("Type the host's IP address first.")
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, on_port)
	if err != OK:
		show_menu("Could not join %s:%d (%s)." % [ip, on_port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	_joining = "%s:%d" % [ip, on_port]
	_join_left = config.join_timeout
	message.text = "Connecting to %s..." % _joining
	return OK


## Plays alone, with no network.
func solo() -> void:
	_close_peer()
	_start()


## Drops any game and connection and shows the main menu with `text`.
func show_menu(text: String) -> void:
	_close_peer()
	playing = false
	_join_left = 0.0
	host_addresses = PackedStringArray()
	version_warning = ""
	for child in world.get_children() + players.get_children():
		child.queue_free()
	# Out of the tree now, so a game started this frame reuses the names, and no
	# host-only system ticks at the menu (the offline peer counts as the server).
	for system in systems_root.get_children():
		systems_root.remove_child(system)
		system.queue_free()
	systems.clear()
	menu.visible = true
	pause_menu.visible = false
	info.visible = false
	message.text = text
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func resume() -> void:
	pause_menu.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func quit() -> void:
	_close_peer()
	get_tree().quit()


func toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN
	)
	fullscreen_button.text = "Fullscreen" if full else "Windowed"


func _notification(what: int) -> void:
	# Say goodbye so clients return to the menu at once instead of timing out.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close_peer()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		toggle_fullscreen()
	elif not playing:
		return
	elif event.is_action_pressed(&"ui_cancel"):
		if pause_menu.visible:
			resume()
		else:
			pause_menu.visible = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not pause_menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _join_left > 0.0:
		_join_left -= delta
		if _join_left <= 0.0:
			show_menu(_unreachable())
	if not playing:
		return
	var count := "Players %d/%d" % [players.get_child_count(), config.max_players]
	if host_addresses.is_empty():
		info.text = count
	else:
		info.text = (
			"Hosting. Friends join: %s  port %d\n%s"
			% [", ".join(host_addresses), int(port.value), count]
		)
	if version_warning:
		info.text += "\n" + version_warning


func _unreachable() -> String:
	return "Couldn't reach %s. Check the IP, that they are hosting, and the port." % _joining


func _start() -> void:
	_join_left = 0.0
	playing = true
	menu.visible = false
	info.visible = true
	var path := HOUSE if ResourceLoader.exists(HOUSE) else FLAT
	var level := (load(path) as PackedScene).instantiate()
	world.add_child(level)
	graph = HouseGraph.from_scene(level)
	load_systems(SYSTEMS_DIR)
	if multiplayer.is_server():
		_add_player(multiplayer.get_unique_id())
	else:
		_send_snapshots.rpc_id(1)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Server only: spawns peer `id`'s player on every peer, at the first spawn
## point nobody stands on (the first one if all are taken).
func _add_player(id: int) -> void:
	var at := Vector3.UP
	var points := _spawn_points()
	if not points.is_empty():
		at = points[0].global_position
	for point in points:
		var free := true
		for player: Node3D in players.get_children():
			if not player.is_queued_for_deletion():
				free = free and player.global_position.distance_to(point.global_position) > 0.5
		if free:
			at = point.global_position
			break
	spawner.spawn([id, at])


## The world's nodes in group `spawn`, in tree order.
func _spawn_points() -> Array[Node3D]:
	var points: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"spawn"):
		if world.is_ancestor_of(node):
			points.append(node)
	return points


func _spawn_player(data: Array) -> Node:
	var player := PLAYER.instantiate()
	player.name = str(data[0])
	player.position = data[1]
	return player


## Both sides: peer `id` sent its version. Equal, or "unknown" on either side,
## finishes our half of the handshake; otherwise the host leaves the peer pending
## (SceneMultiplayer drops it after auth_timeout, or when the joiner hangs up) and
## the joiner hangs up.
func _on_auth(id: int, data: PackedByteArray) -> void:
	var theirs := data.get_string_from_utf8()
	var unchecked := UNKNOWN_VERSION in [theirs, version]
	if unchecked and theirs != version:
		push_warning("Peer %d runs version %s, we run %s: not checked" % [id, theirs, version])
		version_warning = "Can't check versions (no git); if things break, both re-download or clone"
	if theirs == version or unchecked:
		(multiplayer as SceneMultiplayer).complete_auth(id)
	elif not multiplayer.is_server():
		show_menu(
			(
				"Host runs a different version (host %s, you %s). Both run git pull."
				% [theirs, version]
			)
		)


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server() and playing:
		_add_player(id)


## Host only: a joiner whose systems exist asks for their state.
@rpc("any_peer", "call_remote", "reliable")
func _send_snapshots() -> void:
	if not multiplayer.is_server() or not playing:
		return
	var id := multiplayer.get_remote_sender_id()
	for system in systems:
		_apply_snapshot.rpc_id(id, system.name, system.snapshot())


@rpc("authority", "call_remote", "reliable")
func _apply_snapshot(system: StringName, data: Dictionary) -> void:
	var node := systems_root.get_node_or_null(NodePath(String(system)))
	if node in systems:
		node.apply_snapshot(data)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		var player := players.get_node_or_null(str(id))
		if player:
			player.queue_free()


func _close_peer() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return
	peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
