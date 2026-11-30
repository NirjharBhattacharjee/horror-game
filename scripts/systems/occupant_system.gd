## The Occupant system. On the host it owns the `Occupant` and the `ScareDirector`
## and ticks both with dread from `Night` (0 without it), the players' rooms and
## the salted doorways. It burns salt through `Night.break_salt`, hands a
## possession to `Possession.start` (or goes straight to recovering without it),
## and restarts both rules when `Night` starts a night.
## On every peer it keeps the Occupant's `room` (for the drone), flickers the
## target's torch during a windup, and places and plays the scares in
## res://scenes/scares/: each at its `scare_spot` markers, or at the target
## player. A scare with no marker in the house is skipped. On the host, a `Night`
## `world_event` a scare `wants` plays it when the director lets it (`fire`).
## Nothing ticks before `Night` starts a night (the lobby) or once it is finished.
## Every scare is reset whenever the Occupant restarts.
extends Node

## Every peer: the Occupant moved.
signal room_changed(room: String)
## Every peer: the insects should go quiet for `duration`.
signal hush(duration: float)
## Every peer: a scare played.
signal scare_played(id: String)

const SCARES_DIR := "res://scenes/scares"

## Chance per frame that a winding-up target's torch drops out.
@export var flicker_chance := 0.35

var config: GameConfig = preload("res://config/game_config.tres")
## Host only, null on a floor with no rooms.
var occupant: Occupant
var director: ScareDirector
## Every peer: the Occupant's room, "" before it has one.
var room := ""
## Every peer: the player it is winding up on, 0 for none.
var windup_target := 0
## Every peer: scare id -> its placed `Scare`.
var scares := {}
var rng := RandomNumberGenerator.new()

var _main: Node
var _graph := HouseGraph.new()
var _started := false
## The `Night` rule object last seen, so a new night restarts the Occupant.
var _night_rules: Object
var _torch: SpotLight3D
var _torch_energy := 0.0


func _ready() -> void:
	_main = get_node_or_null("../..")
	if _main and "config" in _main and _main.config:
		config = _main.config
	rng.randomize()


func snapshot() -> Dictionary:
	return {"room": room, "windup_target": windup_target}


func apply_snapshot(data: Dictionary) -> void:
	_set_room(data.get("room", ""))
	_windup(data.get("windup_target", 0))


## Host: the possession it started is over (`how` is the Possession system's).
func possession_ended(_how: StringName) -> void:
	if occupant:
		occupant.possession_ended()


## Dread from the `Night` system, 0 without one.
func dread() -> float:
	var rules := _night()
	return rules.dread if rules else 0.0


## The players in the game, not yet freed.
func players() -> Array[Player]:
	var out: Array[Player] = []
	var root: Node = _main.players if _main and "players" in _main else null
	if root:
		for player: Player in root.get_children():
			if not player.is_queued_for_deletion():
				out.append(player)
	return out


## Adds a scare for every scene in SCARES_DIR that can be placed under `root`.
func place_scares(root: Node) -> void:
	var markers := {}
	for node: Node3D in get_tree().get_nodes_in_group(&"scare_spot"):
		if root.is_ancestor_of(node):
			var id: String = node.get_meta("scare", "")
			markers[id] = markers.get(id, []) + [node]
	if not DirAccess.dir_exists_absolute(SCARES_DIR):
		return
	for file in preload("res://scripts/main.gd").scene_files(DirAccess.get_files_at(SCARES_DIR)):
		var scare: Scare = (load(SCARES_DIR.path_join(file)) as PackedScene).instantiate()
		var at: Array[Node3D] = []
		at.assign(markers.get(scare.id, []))
		if at.is_empty() and not scare.at_target:
			scare.free()
			continue
		scare.system = self
		add_child(scare)
		scare.place(at)
		scares[scare.id] = scare


func _process(delta: float) -> void:
	if not _started:
		if _main == null or not _main.playing:
			return
		_begin()
	_flicker()
	if multiplayer.is_server() and occupant:
		_host_tick(delta)


func _begin() -> void:
	_started = true
	if "graph" in _main:
		_graph = _main.graph
	place_scares(_main.world)
	var night := get_node_or_null("../Night")
	if night and night.has_signal("world_event"):
		night.world_event.connect(_on_world_event)
	if multiplayer.is_server():
		_restart()


## Host: a fresh Occupant in a random room away from the spawn points, and a
## fresh director over the scares that were placed.
func _restart() -> void:
	var rooms := _graph.rooms()
	if rooms.is_empty():
		return
	for node: Node3D in get_tree().get_nodes_in_group(&"spawn"):
		if rooms.size() > 1:
			rooms.erase(_graph.room_at(node.global_position))
	var start: String = rooms[rng.randi_range(0, rooms.size() - 1)]
	occupant = Occupant.new(config, _graph, rng, start)
	occupant.moved.connect(func(to: String) -> void: _set_room.rpc(to))
	occupant.windup_started.connect(func(target: int) -> void: _windup.rpc(target))
	occupant.windup_cancelled.connect(func() -> void: _windup.rpc(0))
	occupant.possess.connect(_on_possess)
	occupant.salt_broken.connect(_on_salt_broken)
	var table := ScareDirector.SCARES.filter(
		func(row: Dictionary) -> bool: return scares.has(row.id)
	)
	director = ScareDirector.new(config, _graph, rng, table)
	director.hush.connect(func(duration: float) -> void: _hush.rpc(duration))
	director.scare.connect(_on_scare)
	_set_room.rpc(start)
	_windup.rpc(0)
	_reset_scares.rpc()


func _host_tick(delta: float) -> void:
	var rules := _night()
	if rules != _night_rules:
		var restart := _night_rules != null
		_night_rules = rules
		if restart:
			_restart()
	# The night is over (end card up), or not begun (lobby): no stalking, possession or scares.
	var waiting := rules == null and get_node_or_null("../Night") != null
	if waiting or (rules and rules.finished()):
		return
	var night := get_node_or_null("../Night")
	var salted: Array = night.salted() if night and night.has_method("salted") else []
	var data: Array = []
	for player in players():
		(
			data
			. append(
				{
					"id": player.peer_id(),
					"room": _graph.room_at(player.global_position),
					"free": player.state == Player.State.FREE,
					"torch": player.flashlight.visible,
				}
			)
		)
	var level := dread()
	occupant.tick(delta, level, data, salted)
	director.tick(delta, level, data)


## Host: the director picked a scare; it plays where the scare `aim`s it.
func _on_scare(id: String, _room: String, target: int) -> void:
	var player: Node3D = _main.players.get_node_or_null(str(target)) if _main else null
	var at: Vector3 = scares[id].aim(player)
	if at.is_finite():
		_play.rpc(id, target, at)
	else:
		director.refund()


func _on_possess(target: int) -> void:
	_windup.rpc(0)
	var possession := get_node_or_null("../Possession")
	if not (possession and possession.has_method("start") and possession.start(target)):
		occupant.possession_ended()


## Host: something happened in the house; play the scares that want it.
func _on_world_event(event: String, at: Vector3) -> void:
	if not multiplayer.is_server() or director == null:
		return
	var rules := _night()
	if rules and rules.finished():
		return
	for id: String in scares:
		if scares[id].wants(event, at) and director.fire(id, dread()):
			_play.rpc(id, _nearest(at), at)


## The id of the player nearest `at`, 0 for none.
func _nearest(at: Vector3) -> int:
	var best := 0
	var best_distance := INF
	for player in players():
		var distance := player.global_position.distance_to(at)
		if distance < best_distance:
			best = player.peer_id()
			best_distance = distance
	return best


func _on_salt_broken(doorway: String) -> void:
	var night := get_node_or_null("../Night")
	if night and night.has_method("break_salt"):
		night.break_salt(doorway)


## The `Night` rule object, or null.
func _night() -> Object:
	var night := get_node_or_null("../Night")
	return night.night if night and "night" in night else null


## Every peer: the target's torch drops out at random while it winds up.
func _flicker() -> void:
	if windup_target == 0:
		return
	if not is_instance_valid(_torch):
		var target: Player = _main.players.get_node_or_null(str(windup_target)) if _main else null
		if target == null or target.is_queued_for_deletion():
			_torch = null
			return
		_torch = target.flashlight
		_torch_energy = _torch.light_energy
	_torch.light_energy = 0.0 if rng.randf() < flicker_chance else _torch_energy


@rpc("authority", "call_local", "reliable")
func _set_room(to: String) -> void:
	room = to
	room_changed.emit(to)


@rpc("authority", "call_local", "reliable")
func _windup(target: int) -> void:
	if is_instance_valid(_torch):
		_torch.light_energy = _torch_energy
	_torch = null
	windup_target = target
	if target != 0:
		hush.emit(config.possession_windup)


@rpc("authority", "call_local", "reliable")
func _hush(duration: float) -> void:
	hush.emit(duration)


@rpc("authority", "call_local", "reliable")
func _reset_scares() -> void:
	for scare: Scare in scares.values():
		scare.reset()


@rpc("authority", "call_local", "reliable")
func _play(id: String, target: int, at: Vector3) -> void:
	var scare: Scare = scares.get(id)
	if scare == null:
		return
	var player: Node3D = _main.players.get_node_or_null(str(target)) if _main else null
	scare.spot = at
	scare.play(player)
	scare_played.emit(id)
