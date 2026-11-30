## The Night system. On every peer it puts a cabinet at each `cabinet_spot`, a
## salt line at each `doorway` that takes salt, the crate at the `supply_spot`,
## the priest's notes at each `clue_spot`, a candle at each `candle_spot`, the
## salt ring among them and the hatch at the `hatch_spot`. It fires the camera
## flash and draws the objectives and the cards. On the host it owns the `Night`
## rules, ticks them, and sends every change to the other peers as a snapshot.
## The host starts night 1 once Main is out of its lobby.
## On night 3 each peer tells the host while its player holds speak.
extends Node

## Emitted on every peer for `seal`, `salt`, `refill`, `photo`, `salt_burn`,
## `ring`, `match` and `hatch`.
signal world_event(name: String, position: Vector3)

## The last night that exists.
const LAST_NIGHT := Night.RITE_NIGHT
const CABINET := preload("res://scenes/world/cabinet.tscn")
const SALT_LINE := preload("res://scenes/world/salt_line.tscn")
const CRATE := preload("res://scenes/world/supply_crate.tscn")
const CLUE := preload("res://scenes/world/clue.tscn")
const CANDLE := preload("res://scenes/world/candle.tscn")
const RING := preload("res://scenes/world/salt_ring.tscn")
const HATCH := preload("res://scenes/world/hatch.tscn")
const LABELS := {
	"seal": "Seal the cabinets",
	"salt": "Salt the doorways",
	"photo": "Photograph every room",
	"clues": "Find the priest's notes",
	"ring": "Pour the salt ring at the fireplace",
	"candles": "Set and light the candles",
	"hatch": "Open the hatch",
	"speak": "Everyone: hold V in the living room",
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
	3:
	(
		"NIGHT 3\nAt the fireplace: pour the salt ring, light the candles, open the hatch.\n"
		+ "Then say the name together. Candles are in the crate.\n"
		+ "The job sheet says finish it. Nobody can make you stay."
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
		"A page nailed up beside the storage door:\n"
		+ '"The end of it is %s. I shut it behind the iron in the fireplace.\n'
		+ 'Whoever comes next, finish it."'
	),
]
## The agent's last message; `%s` is the name the crew spoke.
const AGENT_TEXT := 'A message from the agent:\n"Thank you. Bond returned in full."\n— %s'
const LAST_LINE := "You walk out of the front door into the morning."
## The one marked player's last line instead.
const MARKED_LINE := "You walk out of the front door. You are not alone in here."
const FORFEIT_TEXT := (
	"You walk out with the job unfinished.\n"
	+ "The bond is forfeited. The house stays shut.\nEveryone goes home as themselves."
)
const LEAVE_TEXT := "Gather at the entrance"

## How long a title card stays up.
@export var card_time := 4.0
## How long an ending stays up.
@export var end_time := 10.0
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
## Host: picks the name and the marked player. Seed it to fix them.
var rng := RandomNumberGenerator.new()
## Candle node name -> true.
var lit := {}
## Host: the peer whose last line differs, 0 before the ending or on a forfeit.
var marked := 0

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
var _end_text := ""
var _candles := {}
var _ring: Interactable
var _hatch: Interactable
## Host: peer id -> true while it holds speak.
var _speaking := {}
## This peer: whether the host was last told it holds speak.
var _speak_sent := false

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


## Whether objective `id` can move up now.
func unlocked(id: String) -> bool:
	return night != null and night.unlocked(id)


## Candles the crate hands out at a time: one per spot, on night 3 only.
func candle_stock() -> int:
	return _candles.size() if night and night.number == Night.RITE_NIGHT else 0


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
		var clue := _place(CLUE, "Clue%d" % index, marker, false)
		if marker.get_meta("wall", false):
			clue.rotation.z = PI / 2.0  # upright, facing -x
		clue.index = index
		_clues[index] = clue
	var middle := Vector3.ZERO
	for marker: Node3D in _markers(root, &"candle_spot"):
		var candle := _place(CANDLE, "Candle%d" % _candles.size(), marker, false)
		_candles[String(candle.name)] = candle
		middle += marker.global_position
	if not _candles.is_empty():
		# The ring lies among the candles.
		_ring = _place(RING, "SaltRing", _candles.values()[0], false)
		_ring.global_position = middle / _candles.size() + Vector3(0.0, floor_lift, 0.0)
	for marker: Node3D in _markers(root, &"hatch_spot"):
		_hatch = _place(HATCH, "Hatch", marker, true)
		_hatch.door = marker.get_parent().get_node_or_null(^"Fireplace/Hatch")
	for area: Node3D in _markers(root, &"room"):
		if area.get_meta("indoor", false):
			_indoor.append(String(area.get_meta("room_id")))
	_refresh()


## Host: starts night `number` with its objectives and sends it to every peer.
func start_night(number: int) -> void:
	night = Night.new(config, number, _needs(number))
	photographed.clear()
	lit.clear()
	_photo_wait.clear()
	marked = 0
	if number == 1:
		sealed.clear()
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


## Host: the salt ring was poured.
func pour_ring(ring: Node3D) -> void:
	_advance("ring", ring, "ring")


## Host: a candle was set and lit.
func light_candle(candle: Node3D) -> void:
	if unlocked("candles") and not lit.has(String(candle.name)):
		lit[String(candle.name)] = true
		_advance("candles", candle, "match")


## Host: the hatch was opened.
func open_hatch(hatch: Node3D) -> void:
	_advance("hatch", hatch, "hatch")


## The text peer `me` sees at the end of the run.
func ending_text(forfeit: bool, marked_peer: int, me: int) -> String:
	if forfeit:
		return FORFEIT_TEXT
	var spoken := "".join(PackedStringArray(known))
	return AGENT_TEXT % spoken + "\n\n" + (MARKED_LINE if me == marked_peer else LAST_LINE)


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
		"lit": lit.keys(),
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
	lit = _set_of(data.lit)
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
			spawn_props(_main.world)
		return
	# Night 1 waits for the host to end the lobby.
	if multiplayer.is_server() and night == null and _main and not _main.lobby:
		start_night(1)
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
				_main.show_menu(_end_text)
				return
	hud.visible = night != null
	_send_speak()
	if multiplayer.is_server() and night and not night.finished():
		_tick_host(delta)


func _tick_host(delta: float) -> void:
	var players := _players()
	if players.is_empty():
		return
	var standing := 0
	var at := {"entrance": 0, "living": 0, "front_yard": 0}
	var speaking := 0
	for player in players:
		if player.state != Player.State.DOWN:
			standing += 1  # a possessed player is still on their feet
		if player.state != Player.State.FREE:
			continue
		var room: String = _main.graph.room_at(player.global_position)
		if room in at:
			at[room] += 1
		if room == "living" and _speaking.has(player.peer_id()):
			speaking += 1
	var before := night.state
	night.tick(delta, standing, at.entrance, speaking, at.front_yard)
	if night.state == before:
		return
	if night.state == Night.State.LOST:
		start_night(night.number)
	elif night.state == Night.State.WON and night.number < LAST_NIGHT:
		start_night(night.number + 1)
	elif night.finished():
		var forfeit := night.state == Night.State.FORFEIT
		if not forfeit:
			marked = players[rng.randi_range(0, players.size() - 1)].peer_id()
		_changed()
		_finish.rpc(forfeit, marked)
	else:
		_changed()


## Tells the host when this peer's player starts or stops holding speak on night 3.
func _send_speak() -> void:
	var on := (
		night != null
		and night.number == Night.RITE_NIGHT
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and Input.is_action_pressed(&"speak")
	)
	if on != _speak_sent:
		_speak_sent = on
		_set_speaking.rpc_id(1, on)


func _advance(id: String, node: Node3D, event: String) -> void:
	if not unlocked(id) or night.done(id):
		return
	night.progress(id, 1)
	_changed()
	_event.rpc(event, node.global_position)


func _needs(number: int) -> Dictionary:
	if number == 1:
		return {"seal": _cabinets.size(), "salt": _lines.size(), "photo": _indoor.size()}
	if number == 2:
		return {"clues": _clues.size()}
	return {
		"ring": int(_ring != null),
		"candles": _candles.size(),
		"hatch": int(_hatch != null),
		"speak": 1,
	}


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
	for candle_name: String in _candles:
		_candles[candle_name].set_lit(lit.has(candle_name))
		# Not hittable before the ring is poured: the middle spot's box stands on
		# the host's sight line from the room to the ring's centre.
		_candles[candle_name].collision_layer = 1 if unlocked("candles") else 0
	if _ring:
		_ring.set_laid(night != null and night.done("ring"))
	if _hatch:
		_hatch.set_open(night != null and night.done("hatch"))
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


## The run is over: every peer shows its ending, then goes back to the menu.
@rpc("authority", "call_local", "reliable")
func _finish(forfeit: bool, marked_peer: int) -> void:
	_end_text = ending_text(forfeit, marked_peer, multiplayer.get_unique_id())
	_show_card(_end_text, end_time)
	_menu_after_card = true
	if multiplayer.is_server():
		_card_left += host_linger


@rpc("any_peer", "call_local", "reliable")
func _request_photo() -> void:
	if multiplayer.is_server():
		take_photo(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_local", "reliable")
func _set_speaking(on: bool) -> void:
	if not multiplayer.is_server():
		return
	if on:
		_speaking[multiplayer.get_remote_sender_id()] = true
	else:
		_speaking.erase(multiplayer.get_remote_sender_id())


@rpc("authority", "call_local", "reliable")
func _event(event_name: String, at: Vector3) -> void:
	if event_name == "photo" and _flash:
		_flash.global_position = at
		_flash_left = flash_time
		_flash.visible = true
	world_event.emit(event_name, at)
