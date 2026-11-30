## The one scene: main menu, world and players. Host, Join or Solo starts a game
## with ENet high-level multiplayer (host = server, peer id 1). The world is
## res://scenes/house.tscn when it exists, else a flat floor; players spawn at
## the world's nodes in group `spawn`. Esc opens the pause menu. Leaving, a
## failed join or losing the host returns to the main menu with a message.
extends Node

const HOUSE := "res://scenes/house.tscn"
const FLAT := "res://scenes/flat.tscn"
const PLAYER := preload("res://scenes/player.tscn")

@export var config: GameConfig

## True from the start of a game (solo, hosting, or joined) until back at the menu.
var playing := false
## The host's IPv4 addresses, shown so friends know what to type.
var host_addresses := PackedStringArray()

@onready var world: Node3D = $World
@onready var players: Node3D = $Players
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
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_start)
	multiplayer.connection_failed.connect(
		func() -> void:
			show_menu(
				"Could not reach the host. Check the IP, that they are hosting, and the port."
			)
	)
	multiplayer.server_disconnected.connect(
		func() -> void: show_menu("The host left or the connection dropped.")
	)
	show_menu("")


## The IPv4 addresses worth telling a friend: no loopback, no link-local.
static func lan_ipv4s(addresses: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for ip in addresses:
		if ip.is_valid_ip_address() and ip.contains(".") and not ip.begins_with("127."):
			if not ip.begins_with("169.254."):
				out.append(ip)
	return out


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
	message.text = "Connecting to %s:%d..." % [ip, on_port]
	return OK


## Plays alone, with no network.
func solo() -> void:
	_close_peer()
	_start()


## Drops any game and connection and shows the main menu with `text`.
func show_menu(text: String) -> void:
	_close_peer()
	playing = false
	host_addresses = PackedStringArray()
	for child in world.get_children() + players.get_children():
		child.queue_free()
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


func _process(_delta: float) -> void:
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


func _start() -> void:
	playing = true
	menu.visible = false
	info.visible = true
	var path := HOUSE if ResourceLoader.exists(HOUSE) else FLAT
	world.add_child((load(path) as PackedScene).instantiate())
	if multiplayer.is_server():
		_add_player(multiplayer.get_unique_id())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Server only: spawns peer `id`'s player on every peer, at the next spawn point.
func _add_player(id: int) -> void:
	var points := get_tree().get_nodes_in_group(&"spawn").filter(
		func(node: Node) -> bool: return world.is_ancestor_of(node)
	)
	var at := Vector3.UP
	if not points.is_empty():
		at = (points[players.get_child_count() % points.size()] as Node3D).global_position
	spawner.spawn([id, at])


func _spawn_player(data: Array) -> Node:
	var player := PLAYER.instantiate()
	player.name = str(data[0])
	player.position = data[1]
	return player


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server() and playing:
		_add_player(id)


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
