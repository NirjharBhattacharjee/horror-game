## The Occupant: a room in the house graph, a target and a state. No body, no
## pathfinding beyond the graph. Moves only on `tick`.
## Each tick gets every player as {"id": int, "room": String, "free": bool,
## "torch": bool} and the ids of the salted doorways.
## Roaming, it steps to a neighbouring room every `occupant_move_interval`, leaning
## towards players as dread rises, and never through salt. Once dread and the
## cooldown allow it picks a target and stalks it one room every
## `occupant_stalk_interval`; a salted doorway holds it `salt_delay` longer and burns.
## In the target's room it winds up for `possession_windup`, then emits `possess`
## and waits for `possession_ended`, then recovers for `occupant_recover_time`.
class_name Occupant
extends RefCounted

signal moved(room: String)
signal windup_started(target: int)
signal windup_cancelled
signal possess(target: int)
signal salt_broken(doorway: String)

enum State { ROAMING, STALKING, WINDUP, POSSESSING, RECOVERING }

## Float slack, so steps that sum to an interval land on it.
const EPSILON := 1e-6

var room: String
var state := State.ROAMING
## The target's peer id, 0 when there is none.
var target := 0

var _config: GameConfig
var _graph: HouseGraph
var _rng: RandomNumberGenerator
## Seconds until the next step (roaming or stalking), or the windup or recovery ends.
var _left: float
## Seconds since the last possession ended (or since the start).
var _since := 0.0
## The room being entered through salt, or "".
var _crossing := ""


func _init(
	config: GameConfig, graph: HouseGraph, rng: RandomNumberGenerator, start_room: String
) -> void:
	_config = config
	_graph = graph
	_rng = rng
	room = start_room
	_left = config.occupant_move_interval


## The gap between possessions at `dread`.
func cooldown(dread: float) -> float:
	return lerpf(_config.possession_cooldown_max, _config.possession_cooldown_min, dread)


func tick(delta: float, dread: float, players: Array, salted: Array) -> void:
	_since += delta
	_left -= delta
	match state:
		State.ROAMING:
			if dread >= _config.possession_min_dread and _since >= cooldown(dread) - EPSILON:
				target = pick_target(players)
				if target != 0:
					_stalk()
					_check_arrival(players)
					return
			if _left <= EPSILON:
				_left = _config.occupant_move_interval
				_roam(dread, players, salted)
		State.STALKING:
			var goal := _room_of(target, players)
			if goal == "":
				target = pick_target(players)
				if target == 0:
					_crossing = ""
					state = State.ROAMING
					_left = _config.occupant_move_interval
					return
				goal = _room_of(target, players)
			if _check_arrival(players):
				return
			if _left <= EPSILON:
				_stalk_step(goal, salted)
				_check_arrival(players)
		State.WINDUP:
			if _room_of(target, players) != room:
				_stalk()
				windup_cancelled.emit()
			elif _left <= EPSILON:
				state = State.POSSESSING
				possess.emit(target)
		State.RECOVERING:
			if _left <= EPSILON:
				state = State.ROAMING
				target = 0
				_left = _config.occupant_move_interval


## The possession it started is over, however it ended.
func possession_ended() -> void:
	if state != State.POSSESSING:
		return
	state = State.RECOVERING
	_left = _config.occupant_recover_time
	_since = 0.0


## The free player it would take: 2 for being alone in their room, 1 for a torch
## that is off, ties broken by the RNG. 0 when nobody free can be reached.
func pick_target(players: Array) -> int:
	var best: Array[int] = []
	var best_score := -1
	for p: Dictionary in players:
		if not p.free or p.room == "" or (p.room != room and _graph.path(room, p.room).is_empty()):
			continue
		var alone := true
		for other: Dictionary in players:
			if other.id != p.id and other.free and other.room == p.room:
				alone = false
		var score := (2 if alone else 0) + (0 if p.torch else 1)
		if score > best_score:
			best_score = score
			best = []
		if score == best_score:
			best.append(p.id)
	return 0 if best.is_empty() else best[_rng.randi_range(0, best.size() - 1)]


func _stalk() -> void:
	state = State.STALKING
	_left = _config.occupant_stalk_interval


## Starts the windup when it shares the free target's room.
func _check_arrival(players: Array) -> bool:
	if _room_of(target, players) != room:
		return false
	state = State.WINDUP
	_crossing = ""
	_left = _config.possession_windup
	windup_started.emit(target)
	return true


func _stalk_step(goal: String, salted: Array) -> void:
	_left = _config.occupant_stalk_interval
	if _crossing != "":
		var door := _graph.doorway_between(room, _crossing)
		_enter(_crossing)
		_crossing = ""
		salt_broken.emit(door)
		return
	var steps := _graph.path(room, goal)
	if steps.is_empty():
		return
	if _graph.doorway_between(room, steps[0]) in salted:
		_crossing = steps[0]
		_left = _config.salt_delay
		return
	_enter(steps[0])


## One step to an unsalted neighbour. With chance `dread`, the one nearest a player.
func _roam(dread: float, players: Array, salted: Array) -> void:
	var options: Array = []
	for next: String in _graph.neighbours(room):
		if not (_graph.doorway_between(room, next) in salted):
			options.append(next)
	if options.is_empty():
		return
	var pick: String = options[_rng.randi_range(0, options.size() - 1)]
	if _rng.randf() < dread:
		var nearest := -1
		for next: String in options:
			for p: Dictionary in players:
				var d := _graph.distance(next, p.room) if p.room != "" else -1
				if d >= 0 and (nearest < 0 or d < nearest):
					nearest = d
					pick = next
	_enter(pick)


func _enter(next: String) -> void:
	room = next
	moved.emit(room)


## The room of free player `id`, or "" when they are missing or not free.
func _room_of(id: int, players: Array) -> String:
	for p: Dictionary in players:
		if p.id == id:
			return p.room if p.free else ""
	return ""
