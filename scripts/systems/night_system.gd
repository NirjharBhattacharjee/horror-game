## The Night system. On every peer it puts a cabinet at each `cabinet_spot`, a
## salt line at each `doorway` that takes salt, the crate at the `supply_spot`
## and the priest's notes at each `clue_spot`, fires the camera flash, and
## draws the objectives and the cards. On the host it owns the `Night` rules,
## ticks them, and sends every change to the other peers as a snapshot.
extends Node

## Emitted on every peer for `seal`, `salt`, `refill`, `photo` and `salt_burn`.
signal world_event(name: String, position: Vector3)

## The last night that exists. Later nights raise it.
const LAST_NIGHT := 2
const CABINET := preload("res://scenes/world/cabinet.tscn")
const SALT_LINE := preload("res://scenes/world/salt_line.tscn")
const CRATE := preload("res://scenes/world/supply_crate.tscn")
const CLUE := preload("res://scenes/world/clue.tscn")
const LABELS := {
	"seal": "Seal the cabinets",
	"salt": "Salt the doorways",
	"photo": "Photograph every room",
	"clues": "Find the priest's notes",
}
const TITLES := {
	1:
	(
		"NIGHT 1\nSeal the cabinets. Salt the doorways. Photograph every room.\n"
		+ "Salt is in the crate by the door. Left mouse: camera flash."
	),
	2:
	(
		"NIGHT 2\nFind the priest's notes. Each one holds part of its name.\n"
		+ "Once you know it all, hold V by someone it has taken."
	),
}
## What clue `n` says; `%s` is its syllable. The second ends in another hand.
const NOTES := [
	(
		"A diary under the bed, the ink gone brown:\n"
		+ '"It has a name, and it hates to hear it said.\n'
		+ 'I caught the start of it in the night: %s."'
	),
	(
		"A tin in the shed, the paper folded small:\n"
		+ '"Said whole, the name makes it let go of whoever it wears.\n'
		+ 'The middle of it is %s."\n'
		+ "Under that, in a different hand: do not say it at the open hatch"
	),
	(
		"A page nailed inside the storage door:\n"
		+ '"The end of it is %s. I shut it behind the iron in the fireplace.\n'
		+ 'Whoever comes next, finish it."'
	),
]
const END_TEXT := "The job is done.\nThe house is quiet. For now."
const LEAVE_TEXT := "Gather at the entrance"

## How long a title or end card stays up.
@export var card_time := 4.0
## How long a clue's notes stay up.
@export var notes_time := 8.0
## How long the host stays after the end card, so clients leave first.
@export var host_linger := 1.0
@export var flash_time := 0.12
@export var flash_energy := 12.0
@export var flash_range := 12.0
## How far the floor's top sits above a doorway marker; a salt line lies on it.
@export var floor_lift := 0.02

var config: GameConfig = preload("res://config/game_config.tres")
## The night's rules: authoritative on the host, a copy from snapshots on clients.
var night: Night
## Cabinet node name -> true.
var sealed := {}
## Room id -> true, for indoor rooms photographed this night.
var photographed := {}
## The name's syllables as the crew knows them, "" for one not found yet.
var known: Array = ["", "", ""]
## Host: the run's name, from NameGen when night 1 starts.
var name_syllables: Array = []
## Host: picks the name. Seed it to fix the name.
var rng := RandomNumberGenerator.new()

## Doorway id -> true.
var _salted := {}
var _main: Node
var _props: Node3D
var _cabinets := {}
var _lines := {}
## Clue index -> clue.
var _clues := {}
var _indoor: Array[String] = []
var _flash: OmniLight3D
## Host: peer id -> seconds until it may flash again.
var _photo_wait := {}
var _local_wait := 0.0
var _flash_left := 0.0
var _card_left := 0.0
var _menu_after_card := false

@onready var hud: CanvasLayer = $Hud
@onready var objectives_label: Label = $Hud/Objectives
@onready var card: Label = $Hud/Card


func _ready() -> void:
	_main = get_parent()
	while _main and not "players" in _main:
		_main = _main.get_parent()
	if _main and _main.config:
		config = _main.config


## The ids of the doorways with a salt line.
func salted() -> Array:
	return _salted.keys()


## True once every clue has been read. Stays true through night 3.
func name_known() -> bool:
	return not known.has("")


## Whether clue `index` can be read now: from night 2 on, once.
func can_read(index: int) -> bool:
	return night != null and night.number >= 2 and known[index] == ""


## Host: clue `index` was read. Tells every peer its syllable and notes.
func read_clue(index: int) -> void:
	if not can_read(index) or name_syllables.is_empty():
		return
	known[index] = name_syllables[index]
	night.progress("clues", 1)
	_changed()
	_show_notes.rpc(index, known[index])


## Puts the night's props at the markers under `root` and adds them there.
## With no markers it adds nothing.
func spawn_props(root: Node) -> void:
	_props = Node3D.new()
	_props.name = "NightProps"
	root.add_child(_props)
	_flash = OmniLight3D.new()
	_flash.visible = false
	_flash.light_energy = flash_energy
	_flash.omni_range = flash_range
	_flash.shadow_enabled = true
	_props.add_child(_flash)
	for marker: Node3D in _markers(root, &"cabinet_spot"):
		var cabinet := _place(CABINET, "Cabinet%d" % _cabinets.size(), marker, true)
		if marker.get_meta("kit", false):
			cabinet.hide_box()
		_cabinets[String(cabinet.name)] = cabinet
	for marker: Node3D in _markers(root, &"doorway"):
		if marker.get_meta("salt", false):
			var rooms: Array = marker.get_meta("rooms")
			var line := _place(SALT_LINE, "SaltLine%d" % _lines.size(), marker, false)
			line.doorway = HouseGraph.doorway_id(rooms[0], rooms[1])
			_lines[line.doorway] = line
	for marker: Node3D in _markers(root, &"supply_spot"):
		_place(CRATE, "SupplyCrate", marker, true)
	for marker: Node3D in _markers(root, &"clue_spot"):
		var index: int = marker.get_meta("clue")
		var clue := _place(CLUE, "Clue%d" % index, marker, true)
		clue.index = index
		_clues[index] = clue
	for area: Node3D in _markers(root, &"room"):
		if area.get_meta("indoor", false):
			_indoor.append(String(area.get_meta("room_id")))
	_refresh()


## Host: starts night `number` with its objectives and sends it to every peer.
func start_night(number: int) -> void:
	night = Night.new(config, number, _needs(number))
	sealed.clear()
	photographed.clear()
	_photo_wait.clear()
	if number == 1:
		_salted.clear()
		name_syllables = NameGen.make(rng).syllables
	if number <= 2:
		known = ["", "", ""]
	for player: Player in _players():
		player.state = Player.State.FREE
		player.salt_charges = 0
		player.candles = 0
	var possession := get_node_or_null("../Possession")
	if possession and possession.has_method("cancel"):
		possession.cancel()
	_begin_night.rpc(snapshot())


## Host: a cabinet's seal completed.
func seal(cabinet: Node3D) -> void:
	if night == null or sealed.has(String(cabinet.name)):
		return
	sealed[String(cabinet.name)] = true
	night.progress("seal", 1)
	_changed()
	_event.rpc("seal", cabinet.global_position)


## Host: a salt line was laid.
func lay_salt(line: Node3D) -> void:
	if night == null or _salted.has(line.doorway):
		return
	_salted[line.doorway] = true
	night.progress("salt", 1)
	_changed()
	_event.rpc("salt", line.global_position)


## Host: the crate refilled someone's salt.
func refilled(crate: Node3D) -> void:
	_event.rpc("refill", crate.global_position)


## Host: the Occupant burnt the line in `doorway`. A doorway without one is left alone.
func break_salt(doorway: String) -> void:
	if not _salted.has(doorway):
		return
	_salted.erase(doorway)
	if night:
		night.progress("salt", -1)
	_changed()
	var line: Node3D = _lines.get(doorway)
	_event.rpc("salt_burn", line.global_position if line else Vector3.ZERO)


## Host: peer `sender` fires the camera. Returns why it was refused, or "".
func take_photo(sender: int) -> String:
	var player: Player = _main.players.get_node_or_null(str(sender)) if _main else null
	if player == null or night == null:
		return "no player"
	if player.state != Player.State.FREE:
		return "not free"
	if _photo_wait.get(sender, 0.0) > 0.0:
		return "too soon"
	_photo_wait[sender] = config.photo_cooldown
	_event.rpc("photo", player.head.global_position)
	var room: String = _main.graph.room_at(player.global_position)
	if room in _indoor and not photographed.has(room):
		photographed[room] = true
		night.progress("photo", 1)
		_changed()
	return ""


func snapshot() -> Dictionary:
	if night == null:
		return {}
	return {
		"number": night.number,
		"objectives": night.objectives.duplicate(true),
		"dread": night.dread,
		"state": night.state,
		"sealed": sealed.keys(),
		"salted": _salted.keys(),
		"photographed": photographed.keys(),
		"known": known.duplicate(),
	}


func apply_snapshot(data: Dictionary) -> void:
	if data.is_empty():
		return
	night = Night.new(config, data.number, {})
	night.objectives = data.objectives
	night.dread = data.dread
	night.state = data.state
	sealed = _set_of(data.sealed)
	_salted = _set_of(data.salted)
	photographed = _set_of(data.photographed)
	known = data.known.duplicate()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"photo") or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var me := _local_player()
	if me and me.state == Player.State.FREE and _local_wait <= 0.0 and night:
		_local_wait = config.photo_cooldown
		_request_photo.rpc_id(1)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_instance_valid(_props):
		if _main and _main.playing:
			_begin()
		return
	_local_wait = maxf(_local_wait - delta, 0.0)
	for peer: int in _photo_wait:
		_photo_wait[peer] -= delta
	_flash_left -= delta
	_flash.visible = _flash_left > 0.0
	if _card_left > 0.0:
		_card_left -= delta
		if _card_left <= 0.0:
			card.visible = false
			if _menu_after_card:
				_main.show_menu(END_TEXT)
				return
	hud.visible = night != null
	if multiplayer.is_server() and night and not night.finished():
		_tick_host(delta)


func _begin() -> void:
	spawn_props(_main.world)
	if multiplayer.is_server():
		start_night(1)


func _tick_host(delta: float) -> void:
	var players := _players()
	if players.is_empty():
		return
	var standing := 0
	var in_entrance := 0
	for player in players:
		if player.state != Player.State.DOWN:
			standing += 1  # a possessed player is still on their feet
		if (
			player.state == Player.State.FREE
			and _main.graph.room_at(player.global_position) == "entrance"
		):
			in_entrance += 1
	var before := night.state
	night.tick(delta, standing, in_entrance)
	if night.state == before:
		return
	if night.state == Night.State.LOST:
		start_night(night.number)
	elif night.state == Night.State.WON and night.number < LAST_NIGHT:
		start_night(night.number + 1)
	elif night.state == Night.State.WON:
		_changed()
		_finish.rpc()
	else:
		_changed()


func _needs(number: int) -> Dictionary:
	if number == 1:
		return {"seal": _cabinets.size(), "salt": _lines.size(), "photo": _indoor.size()}
	if number == 2:
		return {"clues": _clues.size()}
	return {}


## Centred on the marker, or lying on the floor at it.
func _place(scene: PackedScene, node_name: String, marker: Node3D, centred: bool) -> Interactable:
	var node: Interactable = scene.instantiate()
	node.name = node_name
	node.night = self
	_props.add_child(node)
	var lift := -node.size.y / 2.0 if centred else floor_lift
	node.global_position = marker.global_position + Vector3(0.0, lift, 0.0)
	return node


func _markers(root: Node, group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(group):
		if root.is_ancestor_of(node):
			out.append(node)
	return out


func _players() -> Array[Player]:
	var out: Array[Player] = []
	if _main:
		for player: Player in _main.players.get_children():
			if not player.is_queued_for_deletion():
				out.append(player)
	return out


func _local_player() -> Player:
	return _main.players.get_node_or_null(str(multiplayer.get_unique_id())) if _main else null


func _set_of(keys: Array) -> Dictionary:
	var out := {}
	for key in keys:
		out[key] = true
	return out


func _show_card(text: String, time := card_time) -> void:
	card.text = text
	card.visible = true
	_card_left = time


func _changed() -> void:
	_sync.rpc(snapshot())


func _refresh() -> void:
	for cabinet_name: String in _cabinets:
		_cabinets[cabinet_name].set_sealed(sealed.has(cabinet_name))
	for doorway: String in _lines:
		_lines[doorway].set_laid(_salted.has(doorway))
	var lines := PackedStringArray()
	if night:
		for objective: Dictionary in night.objectives:
			lines.append(
				(
					"%s  %d/%d"
					% [LABELS.get(objective.id, objective.id), objective.done, objective.need]
				)
			)
		if night.number >= 2:
			var parts := known.map(
				func(s: String) -> String: return s.to_upper() if s != "" else "_"
			)
			lines.append("Name: %s" % " · ".join(PackedStringArray(parts)))
		if night.state == Night.State.LEAVING:
			lines.append(LEAVE_TEXT)
	objectives_label.text = "\n".join(lines)


@rpc("authority", "call_local", "reliable")
func _sync(data: Dictionary) -> void:
	if not multiplayer.is_server():
		apply_snapshot(data)
	_refresh()


## A night starts: show its card and walk this peer's player to a spawn point.
@rpc("authority", "call_local", "reliable")
func _begin_night(data: Dictionary) -> void:
	_sync(data)
	_show_card(TITLES.get(night.number, "NIGHT %d" % night.number))
	var me := _local_player()
	var spawns: Array = _markers(_main.world, &"spawn") if me else []
	if spawns.is_empty():
		return
	var ids: Array = _players().map(func(p: Player) -> int: return p.peer_id())
	ids.sort()
	me.set_controlled(false)
	me.global_position = spawns[ids.find(me.peer_id()) % spawns.size()].global_position
	me.velocity = Vector3.ZERO


## Someone read clue `index`: everyone sees its notes.
@rpc("authority", "call_local", "reliable")
func _show_notes(index: int, syllable: String) -> void:
	_show_card(NOTES[index] % syllable, notes_time)


@rpc("authority", "call_local", "reliable")
func _finish() -> void:
	_show_card(END_TEXT)
	_menu_after_card = true
	if multiplayer.is_server():
		_card_left += host_linger


@rpc("any_peer", "call_local", "reliable")
func _request_photo() -> void:
	if multiplayer.is_server():
		take_photo(multiplayer.get_remote_sender_id())


@rpc("authority", "call_local", "reliable")
func _event(event_name: String, at: Vector3) -> void:
	if event_name == "photo" and _flash:
		_flash.global_position = at
		_flash_left = flash_time
		_flash.visible = true
	world_event.emit(event_name, at)
