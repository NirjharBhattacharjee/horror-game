## The Occupant rule object on a hand-built graph:
##   a - b - c - d
##       |
##       e
extends TestCase

var config: GameConfig = preload("res://config/game_config.tres")
var events: Array = []


func test_roams_one_neighbour_at_a_time() -> void:
	var o := _new("a")
	o.tick(config.occupant_move_interval - 0.5, 0.0, [], [])
	check_eq(events, [], "no step before the interval")
	var at := "a"
	for i in 20:
		o.tick(config.occupant_move_interval / 2.0, 0.0, [], [])
		o.tick(config.occupant_move_interval / 2.0, 0.0, [], [])
		check(o.room in _graph().neighbours(at), "step %d: %s -> %s" % [i, at, o.room])
		at = o.room
	check_eq(events.size(), 20, "one step per interval")


func test_roaming_never_crosses_salt() -> void:
	var o := _new("a")
	for i in 10:
		o.tick(config.occupant_move_interval, 0.0, [], ["a|b"])
	check_eq(o.room, "a", "held by the line")
	check_eq(events, [], "and burns nothing")


func test_picks_the_lone_player_with_the_torch_off() -> void:
	var o := _new("a")
	var players := [
		_p(1, "c", true),
		_p(2, "d", false),
		_p(3, "d", false),
		_p(4, "e", false),
		{"id": 5, "room": "b", "free": false, "torch": false},
	]
	check_eq(o.pick_target(players), 4, "alone and dark")
	players.remove_at(3)
	check_eq(o.pick_target(players), 1, "alone beats dark")


func test_never_targets_below_min_dread_or_inside_the_cooldown() -> void:
	var low := _new("a")
	var below := config.possession_min_dread - 0.01
	for i in 30:
		low.tick(10.0, below, [_p(1, low.room, false)], [])
	check_eq(low.state, Occupant.State.ROAMING, "never below possession_min_dread")
	var o := _new("a")
	var wait := o.cooldown(1.0)
	o.tick(wait - 1.0, 1.0, [], [])
	o.tick(0.5, 1.0, [_p(1, o.room, false)], [])
	check_eq(o.state, Occupant.State.ROAMING, "not inside the cooldown")
	o.tick(0.5, 1.0, [_p(1, o.room, false)], [])
	check_eq(o.state, Occupant.State.WINDUP, "once it is over")


func test_the_cooldown_by_dread() -> void:
	var o := _new("a")
	check_eq(o.cooldown(0.0), config.possession_cooldown_max, "dread 0")
	var mid := (config.possession_cooldown_max + config.possession_cooldown_min) / 2.0
	check(is_equal_approx(o.cooldown(0.5), mid), "dread 0.5 is halfway")
	check_eq(o.cooldown(1.0), config.possession_cooldown_min, "dread 1")


func test_stalks_along_the_shortest_path() -> void:
	var o := _hunting("a")
	var players := [_p(7, "d", true)]
	o.tick(0.0, 1.0, players, [])
	check_eq(o.state, Occupant.State.STALKING, "stalking")
	check_eq(o.target, 7, "the target")
	o.tick(config.occupant_stalk_interval - 0.5, 1.0, players, [])
	check_eq(events, [], "not before the interval")
	o.tick(0.5, 1.0, players, [])
	o.tick(config.occupant_stalk_interval, 1.0, players, [])
	o.tick(config.occupant_stalk_interval, 1.0, players, [])
	check_eq(
		events,
		[["moved", "b"], ["moved", "c"], ["moved", "d"], ["windup_started", 7]],
		"one room per interval, then the windup"
	)


func test_salt_holds_it_and_burns_once() -> void:
	var o := _hunting("a")
	var players := [_p(7, "d", true)]
	var salted := ["b|c"]
	o.tick(0.0, 1.0, players, salted)
	o.tick(config.occupant_stalk_interval, 1.0, players, salted)
	o.tick(config.occupant_stalk_interval, 1.0, players, salted)
	check_eq(o.room, "b", "at the line")
	o.tick(config.salt_delay - 0.5, 1.0, players, salted)
	check_eq(o.room, "b", "held for salt_delay")
	o.tick(0.5, 1.0, players, salted)
	check_eq(o.room, "c", "through")
	o.tick(config.occupant_stalk_interval, 1.0, players, salted)
	var burns := events.filter(func(e: Array) -> bool: return e[0] == "salt_broken")
	check_eq(burns, [["salt_broken", "b|c"]], "burnt once")


func test_leaving_the_room_cancels_the_windup() -> void:
	var o := _hunting("d")
	o.tick(0.0, 1.0, [_p(7, "d", true)], [])
	check_eq(o.state, Occupant.State.WINDUP, "winding up")
	o.tick(1.0, 1.0, [_p(7, "c", true)], [])
	check_eq(o.state, Occupant.State.STALKING, "back to stalking")
	check(events.has(["windup_cancelled"]), "cancelled")
	o.tick(config.occupant_stalk_interval, 1.0, [_p(7, "c", true)], [])
	check_eq(o.state, Occupant.State.WINDUP, "follows and winds up again")


func test_possesses_after_exactly_the_windup_then_recovers() -> void:
	var o := _hunting("d")
	var players := [_p(7, "d", true)]
	o.tick(0.0, 1.0, players, [])
	o.tick(config.possession_windup - 0.5, 1.0, players, [])
	check(not events.has(["possess", 7]), "not before possession_windup")
	o.tick(0.5, 1.0, players, [])
	check(events.has(["possess", 7]), "possess at possession_windup")
	check_eq(o.state, Occupant.State.POSSESSING, "possessing")
	o.tick(100.0, 1.0, players, [])
	check_eq(o.state, Occupant.State.POSSESSING, "until the possession ends")
	o.possession_ended()
	o.tick(config.occupant_recover_time - 0.5, 1.0, players, [])
	check_eq(o.state, Occupant.State.RECOVERING, "recovering")
	o.tick(0.5, 1.0, players, [])
	check_eq(o.state, Occupant.State.ROAMING, "back after occupant_recover_time")


func test_no_free_target_left_goes_back_to_roaming() -> void:
	var o := _hunting("a")
	o.tick(0.0, 1.0, [_p(7, "d", true)], [])
	o.tick(1.0, 1.0, [{"id": 7, "room": "d", "free": false, "torch": true}], [])
	check_eq(o.state, Occupant.State.ROAMING, "roaming")


func _graph() -> HouseGraph:
	var g := HouseGraph.new()
	for room in ["a", "b", "c", "d", "e"]:
		g._neighbours[room] = []
	for pair in [["a", "b"], ["b", "c"], ["c", "d"], ["b", "e"]]:
		g._add_doorway(Vector3.ZERO, pair, true)
	return g


func _new(room: String) -> Occupant:
	var rng := RandomNumberGenerator.new()
	rng.seed = 45
	var o := Occupant.new(config, _graph(), rng, room)
	o.moved.connect(func(r: String) -> void: events.append(["moved", r]))
	o.windup_started.connect(func(t: int) -> void: events.append(["windup_started", t]))
	o.windup_cancelled.connect(func() -> void: events.append(["windup_cancelled"]))
	o.possess.connect(func(t: int) -> void: events.append(["possess", t]))
	o.salt_broken.connect(func(d: String) -> void: events.append(["salt_broken", d]))
	return o


## An Occupant at dread 1 whose cooldown has run out, standing in `room`.
func _hunting(room: String) -> Occupant:
	var o := _new(room)
	o.tick(o.cooldown(1.0), 1.0, [], [])
	o.room = room
	events.clear()
	return o


func _p(id: int, room: String, torch: bool) -> Dictionary:
	return {"id": id, "room": room, "free": true, "torch": torch}
