## Picks what scares the crew and when. Moves only on `tick`.
## After a gap (`scare_gap_max` at dread 0 down to `scare_gap_min` at dread 1) it
## picks by weight among scares whose room has a free player in it or next to it,
## whose own cooldown is over, whose `min_dread` is reached, and which did not
## play last. `false_alarm_chance` of picks come from the false alarms. A loud
## scare is preceded by `hush(scare_hush_time)`.
## A scare row: {id, rooms, min_dread, cooldown, weight, loud, false_alarm}, plus
## `alone` for one that needs its target alone in the room. Empty `rooms`: any room.
## An `event` row is never picked: something in the house sets it off (`fire`),
## and it plays when `chance` comes up (1 when missing).
## Players are {"id": int, "room": String, "free": bool}, as `Occupant` takes them.
class_name ScareDirector
extends RefCounted

signal hush(duration: float)
signal scare(id: String, room: String, target: int)

const EPSILON := 1e-6
const INDOOR := [
	"entrance",
	"room1",
	"living",
	"room2",
	"dining",
	"nook",
	"bathroom",
	"corridor",
	"kitchen",
	"room3",
]
## The scare table. Cooldowns are seconds before the same scare may play again.
const SCARES := [
	{
		"id": "possum",
		"rooms": INDOOR,
		"min_dread": 0.0,
		"cooldown": 60.0,
		"weight": 2.0,
		"loud": false,
		"false_alarm": true,
	},
	{
		"id": "silence",
		"rooms": [],
		"min_dread": 0.0,
		"cooldown": 45.0,
		"weight": 1.0,
		"loud": false,
		"false_alarm": true,
	},
	{
		"id": "breath",
		"rooms": [],
		"alone": true,
		"min_dread": 0.2,
		"cooldown": 90.0,
		"weight": 1.0,
		"loud": false,
		"false_alarm": false,
	},
	{
		"id": "glimpse",
		"rooms": [],
		"min_dread": 0.3,
		"cooldown": 90.0,
		"weight": 1.5,
		"loud": false,
		"false_alarm": false,
	},
	{
		"id": "walker",
		"rooms": ["corridor"],
		"min_dread": 0.1,
		"cooldown": 120.0,
		"weight": 2.0,
		"loud": false,
		"false_alarm": false,
	},
	{
		"id": "hatch",
		"rooms": ["living"],
		"min_dread": 0.0,
		"cooldown": 120.0,
		"weight": 2.0,
		"loud": false,
		"false_alarm": false,
	},
	{
		"id": "face",
		"rooms": ["kitchen", "bathroom", "room2"],
		# Event scares skip the hush on purpose: the player's own action sets them off.
		"event": true,
		"chance": 0.7,
		"min_dread": 0.0,
		"cooldown": 60.0,
		"weight": 1.0,
		"loud": true,
		"false_alarm": false,
	},
	{
		"id": "photo",
		"rooms": INDOOR,
		# Event scares skip the hush on purpose: the player's own action sets them off.
		"event": true,
		"chance": 0.35,
		"min_dread": 0.15,
		"cooldown": 120.0,
		"weight": 1.0,
		"loud": true,
		"false_alarm": false,
	},
	{
		"id": "mattress",
		"rooms": ["backyard"],
		"min_dread": 0.1,
		"cooldown": 150.0,
		"weight": 1.5,
		"loud": false,
		"false_alarm": false,
	},
	{
		"id": "hands",
		"rooms": ["storage"],
		"min_dread": 0.25,
		"cooldown": 150.0,
		"weight": 2.0,
		"loud": true,
		"false_alarm": false,
	},
	{
		"id": "shadow",
		"rooms": ["room2"],
		"min_dread": 0.1,
		"cooldown": 120.0,
		"weight": 2.0,
		"loud": false,
		"false_alarm": false,
	},
	{
		"id": "curtains",
		"rooms": ["room1"],
		"min_dread": 0.0,
		"cooldown": 120.0,
		"weight": 2.0,
		"loud": false,
		"false_alarm": false,
	},
	{
		"id": "knocking",
		"rooms": ["storage"],
		"min_dread": 0.0,
		"cooldown": 90.0,
		"weight": 1.5,
		"loud": false,
		"false_alarm": false,
	},
]

## The id of the last scare played, or "".
var last := ""

var _config: GameConfig
var _graph: HouseGraph
var _rng: RandomNumberGenerator
var _table: Array
var _since := 0.0
## id -> seconds until it may play again.
var _cooling := {}
## A loud scare waiting out its hush: [id, room, target], or [].
var _pending: Array = []
var _hush_left := 0.0
## What `refund` puts back, from before the last pick: [last, _since, cooling].
var _before: Array = []


func _init(
	config: GameConfig, graph: HouseGraph, rng: RandomNumberGenerator, table: Array = SCARES
) -> void:
	_config = config
	_graph = graph
	_rng = rng
	_table = table


## The gap between scares at `dread`.
func gap(dread: float) -> float:
	return lerpf(_config.scare_gap_max, _config.scare_gap_min, dread)


func tick(delta: float, dread: float, players: Array) -> void:
	for id: String in _cooling:
		_cooling[id] -= delta
	if not _pending.is_empty():
		_hush_left -= delta
		if _hush_left <= EPSILON:
			var fire := _pending
			_pending = []
			_since = 0.0
			scare.emit(fire[0], fire[1], fire[2])
		return
	_since += delta
	if _since < gap(dread) - EPSILON:
		return
	var pick := _pick(dread, players)
	if pick.is_empty():
		return
	var row: Dictionary = pick[0]
	_before = [last, _since, _cooling.get(row.id, 0.0)]
	last = row.id
	_cooling[row.id] = row.cooldown
	if row.loud:
		_pending = [row.id, pick[1], pick[2]]
		_hush_left = _config.scare_hush_time
		hush.emit(_config.scare_hush_time)
		return
	_since = 0.0
	scare.emit(row.id, pick[1], pick[2])


## The scare just sent by `scare` could not play: put back its cooldown, `last`
## and the gap, so the next tick picks again.
func refund() -> void:
	if _before.is_empty():
		return
	_cooling[last] = _before[2]
	last = _before[0]
	_since = _before[1]
	_before = []


## An `event` scare was set off. True when it plays: its cooldown is over, `min_dread`
## is reached and its `chance` comes up. Playing starts its cooldown, restarts the
## gap and makes it `last`, as a picked scare does.
func fire(id: String, dread: float) -> bool:
	for row: Dictionary in _table:
		if row.id != id:
			continue
		if _cooling.get(id, 0.0) > EPSILON or dread < row.min_dread:
			return false
		if _rng.randf() >= row.get("chance", 1.0):
			return false
		_cooling[id] = row.cooldown
		_since = 0.0
		last = id
		return true
	return false


## [row, room, target] or [] when nothing can play.
func _pick(dread: float, players: Array) -> Array:
	var real: Array = []
	var alarms: Array = []
	for row: Dictionary in _table:
		if row.id == last or _cooling.get(row.id, 0.0) > EPSILON or dread < row.min_dread:
			continue
		if row.get("event", false):
			continue
		var spots := _spots(row, players)
		if not spots.is_empty():
			(alarms if row.false_alarm else real).append([row, spots])
	var alarm := _rng.randf() < _config.false_alarm_chance
	var pool := alarms if alarm else real
	if pool.is_empty():
		pool = real if alarm else alarms
	if pool.is_empty():
		return []
	var weights := PackedFloat32Array()
	for option: Array in pool:
		weights.append(option[0].weight)
	var chosen: Array = pool[_rng.rand_weighted(weights)]
	var spot: Array = chosen[1][_rng.randi_range(0, chosen[1].size() - 1)]
	return [chosen[0], spot[0], spot[1]]


## Where `row` could play: [room, target] pairs, a free player in the room or next to it.
func _spots(row: Dictionary, players: Array) -> Array:
	var out: Array = []
	for p: Dictionary in players:
		if not p.free or p.room == "":
			continue
		if row.get("alone", false):
			if _alone(p, players) and (row.rooms.is_empty() or p.room in row.rooms):
				out.append([p.room, p.id])
			continue
		if row.rooms.is_empty():
			out.append([p.room, p.id])
			continue
		for room: String in row.rooms:
			if room == p.room or room in _graph.neighbours(p.room):
				out.append([room, p.id])
	return out


func _alone(p: Dictionary, players: Array) -> bool:
	for other: Dictionary in players:
		if other.id != p.id and other.free and other.room == p.room:
			return false
	return true
