## The Audio system: the mix, on every peer. No rules, nothing networked; it
## listens to the other systems and the house.
## - Each `room` area sends the 3D sources in it to its reverb bus.
## - A 3D source in another room from the listener goes through `Muffled<bus>`
##   (low-passed, then its own bus, so its volume slider still applies).
## - The ambience bed: insects and wind outside (faint and muffled indoors),
##   room tone indoors, the fridge as a 3D source in the kitchen.
## - The drone follows the doors between the listener and the Occupant.
## - On the Occupant's `hush` the insects fade out, and back after it.
## - Footsteps at every player, by speed and their room's `surface`.
## - Each `Night` `world_event` plays its cues where it happened.
extends Node

## Emitted for every cue this system asks for, even one with no file yet.
signal cue_played(cue: StringName, position: Vector3)

## `reverb` metadata -> bus.
const REVERB_BUS := {
	"small": &"ReverbSmall",
	"tile": &"ReverbTile",
	"room": &"ReverbRoom",
	"hall": &"ReverbHall",
	"outside": &"ReverbOutside",
}
## `world_event` name -> its cues, in order. A number waits that many seconds
## before the next cue.
const EVENT_CUES := {
	"seal": [&"tape", 0.4, &"cabinet_shut"],
	"salt": [&"salt_pour"],
	"ring": [&"salt_pour"],
	"match": [&"match"],
	"hatch": [&"hatch"],
	"salt_burn": [&"salt_burn"],
	"photo": [&"shutter"],
}
const MUFFLED := &"Muffled"

## How much of a source an area sends to its reverb bus.
@export var reverb_amount := 0.6
## The outside beds heard through the walls.
@export var through_wall_db := -12.0
@export var room_tone_db := -18.0
## How long the insects take to fade out or back on a hush.
@export var hush_fade := 0.6
## Metres walked per footstep.
@export var stride := 0.7
## Slower than this (m/s) is standing still.
@export var step_speed := 0.5
## The fridge's height above the kitchen floor.
@export var fridge_height := 0.9

## Insect level from 0 to 1, after any hush.
var insect_gain := 1.0

var _main: Node
var _started := false
## room_id -> [surface, indoor].
var _rooms := {}
## Every 3D sound under the game, with its own bus in meta "bus".
var _sources: Array[AudioStreamPlayer3D] = []
var _insects: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _room_tone: AudioStreamPlayer
var _hush_left := 0.0
## Player node name -> [last position, metres since the last step, last variant].
var _walk := {}
## Event cues still to play: [seconds left, the rest of the cue list, position].
var _later: Array = []

@onready var drone: Drone = $Drone


func _ready() -> void:
	_main = get_parent()
	while _main and not "players" in _main:
		_main = _main.get_parent()
	get_tree().node_added.connect(_on_node_added)


func _process(delta: float) -> void:
	if not _started:
		if _main and _main.playing:
			_begin()
		return
	_play_later(delta)
	var here := listener_room()
	_mix_sources(here)
	_mix_beds(here, delta)
	var occupant := get_node_or_null("../Occupant")
	var there: String = occupant.get("room") if occupant and "room" in occupant else ""
	drone.set_distance(doors(here, there))
	if _main:
		for player in _main.players.get_children():
			_footsteps(player, delta)


## Nothing to share: every peer mixes from what it sees.
func snapshot() -> Dictionary:
	return {}


func apply_snapshot(_data: Dictionary) -> void:
	pass


## The reverb bus for a `reverb` value; Master for an unknown one.
static func reverb_bus(reverb: String) -> StringName:
	return REVERB_BUS.get(reverb, &"Master")


## The listener's room, "" when there is no camera or it is outside every room.
func listener_room() -> String:
	var camera := get_viewport().get_camera_3d()
	return _main.graph.room_at(camera.global_position) if camera and _main else ""


## Doors from room `a` to room `b`; -1 when either is unknown or they don't connect.
func doors(a: String, b: String) -> int:
	return -1 if a == "" or b == "" or not _main else _main.graph.distance(a, b)


## The muffled bus that feeds `bus`: `Muffled<bus>`, or plain `Muffled`
## (which goes to Master) for a bus with none.
static func muffled_bus(bus: StringName) -> StringName:
	var own := StringName(MUFFLED + bus)
	return own if AudioServer.get_bus_index(own) >= 0 else MUFFLED


## Whether a source in `source_room` is heard muffled from `listener`: any
## other room, by the house graph, not a raycast. Outside every room is never muffled.
func muffled(source_room: String, listener: String) -> bool:
	return source_room != "" and listener != "" and doors(source_room, listener) != 0


## Plays `cue` at `position` and tells `cue_played`.
func play_at(cue: StringName, position: Vector3, variant := -1) -> AudioStreamPlayer3D:
	cue_played.emit(cue, position)
	return Sfx.play_3d(self, cue, position, variant)


func _begin() -> void:
	_started = true
	for area: Area3D in get_tree().get_nodes_in_group(&"room"):
		if not _main.is_ancestor_of(area):
			continue
		_rooms[String(area.get_meta("room_id"))] = [
			String(area.get_meta("surface", "")), area.get_meta("indoor", false)
		]
		area.reverb_bus_enabled = true
		area.reverb_bus_name = reverb_bus(String(area.get_meta("reverb", "")))
		area.reverb_bus_amount = reverb_amount
		area.reverb_bus_uniformity = 0.0
		# Where rooms overlap, the smaller one wins.
		var box: Vector3 = (area.get_child(0).shape as BoxShape3D).size
		area.priority = -int(box.x * box.y * box.z)
		if area.get_meta("room_id") == "kitchen":
			var shape: Node3D = area.get_child(0)
			var floor_at: float = shape.global_position.y - (shape.shape as BoxShape3D).size.y / 2.0
			var at := Vector3(
				shape.global_position.x, floor_at + fridge_height, shape.global_position.z
			)
			Sfx.play_3d(self, &"amb_fridge", at)
	_insects = Sfx.play(self, &"amb_insects")
	_wind = Sfx.play(self, &"amb_wind")
	_room_tone = Sfx.play(self, &"amb_room")
	var night := get_node_or_null("../Night")
	if night and night.has_signal(&"world_event"):
		night.world_event.connect(_on_world_event)
	var occupant := get_node_or_null("../Occupant")
	if occupant and occupant.has_signal(&"hush"):
		occupant.hush.connect(_on_hush)


func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer3D and _main and _main.is_ancestor_of(node):
		_sources.append(node)


func _mix_sources(here: String) -> void:
	_sources = _sources.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	for source in _sources:
		if not source.is_inside_tree():
			continue
		if not source.has_meta("bus"):
			source.set_meta("bus", source.bus)
		var there: String = _main.graph.room_at(source.global_position)
		var own: StringName = source.get_meta("bus")
		source.bus = muffled_bus(own) if muffled(there, here) else own


func _mix_beds(here: String, delta: float) -> void:
	var indoor: bool = _rooms.get(here, ["", false])[1]
	_hush_left -= delta
	insect_gain = move_toward(insect_gain, 0.0 if _hush_left > 0.0 else 1.0, delta / hush_fade)
	var outside_db := through_wall_db if indoor else 0.0
	for bed: AudioStreamPlayer in [_insects, _wind]:
		if bed:
			bed.bus = muffled_bus(&"Ambience") if indoor else &"Ambience"
			bed.volume_db = outside_db
	if _insects:
		_insects.volume_db = maxf(outside_db + linear_to_db(insect_gain), -80.0)
	if _room_tone:
		_room_tone.volume_db = room_tone_db if indoor else -80.0


## A step each `stride` metres walked faster than `step_speed`, on the room's
## surface, never the same variant twice running.
func _footsteps(player: Node3D, delta: float) -> void:
	var at := player.global_position
	var walk: Array = _walk.get(player.name, [at, 0.0, -1])
	var moved := Vector2(at.x - walk[0].x, at.z - walk[0].z).length()
	walk[0] = at
	_walk[player.name] = walk
	var free: bool = player.get("state") == Player.State.FREE
	if delta <= 0.0 or moved / delta < step_speed or not free:
		return
	walk[1] += moved
	if walk[1] < stride:
		return
	walk[1] = 0.0
	var surface: String = _rooms.get(_main.graph.room_at(at), [""])[0]
	if surface == "":
		return
	var cue := StringName("step_" + surface)
	var count := Sfx.variants(cue)
	var pick := -1
	if count > 1:
		pick = randi() % count if walk[2] < 0 else (walk[2] + 1 + randi() % (count - 1)) % count
	walk[2] = pick
	play_at(cue, at, pick)


func _on_world_event(event_name: String, at: Vector3) -> void:
	_play_cues(EVENT_CUES.get(event_name, []), at)


## Plays `cues` up to the first wait, and queues the rest.
func _play_cues(cues: Array, at: Vector3) -> void:
	for i in cues.size():
		if cues[i] is float:
			_later.append([cues[i], cues.slice(i + 1), at])
			return
		play_at(cues[i], at)


func _play_later(delta: float) -> void:
	var due := []
	for item: Array in _later:
		item[0] -= delta
		if item[0] <= 0.0:
			due.append(item)
	for item: Array in due:
		_later.erase(item)
		_play_cues(item[1], item[2])


func _on_hush(duration: float) -> void:
	_hush_left = duration
