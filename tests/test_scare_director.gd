## The ScareDirector on a hand-built graph (a - b - c) with tables made per test.
extends TestCase

var config: GameConfig = preload("res://config/game_config.tres")
var fired: Array = []
var hushes: Array = []


func test_no_scare_before_the_gap() -> void:
	var d := _new([_row("x")])
	d.tick(d.gap(0.0) - 0.5, 0.0, [_p(1, "a")])
	check_eq(fired, [], "nothing yet")
	d.tick(0.5, 0.0, [_p(1, "a")])
	check_eq(fired, [["x", "a", 1]], "one at the gap")


func test_the_gap_by_dread() -> void:
	var d := _new([_row("x")])
	check_eq(d.gap(0.0), config.scare_gap_max, "dread 0")
	check_eq(d.gap(1.0), config.scare_gap_min, "dread 1")
	d.tick(config.scare_gap_min, 1.0, [_p(1, "a")])
	check_eq(fired.size(), 1, "dread 1 fires at scare_gap_min")


func test_only_in_or_next_to_a_room_with_a_player() -> void:
	var d := _new([_row("x", ["c"])])
	for i in 5:
		d.tick(d.gap(0.0), 0.0, [_p(1, "a")])
	check_eq(fired, [], "a is two rooms from c")
	d.tick(0.1, 0.0, [_p(1, "b")])
	check_eq(fired, [["x", "c", 1]], "b is next to c")


func test_never_twice_running() -> void:
	var d := _new([_row("x"), _row("y"), _row("z")])
	for i in 200:
		d.tick(d.gap(0.0), 0.0, [_p(1, "a")])
	check_eq(fired.size(), 200, "one per gap")
	for i in range(1, fired.size()):
		check(fired[i][0] != fired[i - 1][0], "pick %d repeats %s" % [i, fired[i][0]])
	var lone := _new([_row("x")])
	fired.clear()
	for i in 3:
		lone.tick(lone.gap(0.0), 0.0, [_p(1, "a")])
	check_eq(fired.size(), 1, "a lone scare waits for another to play")


func test_per_scare_cooldowns() -> void:
	var slow := _row("slow")
	slow.cooldown = 100.0
	var d := _new([slow, _row("x"), _row("y")])
	var slow_times: Array[float] = []
	var now := 0.0
	for i in 300:
		var before := fired.size()
		d.tick(10.0, 1.0, [_p(1, "a")])
		now += 10.0
		if fired.size() > before and fired.back()[0] == "slow":
			slow_times.append(now)
	check(slow_times.size() > 3, "slow still plays")
	for i in range(1, slow_times.size()):
		check(slow_times[i] - slow_times[i - 1] >= 100.0, "slow waits its cooldown")


func test_a_loud_scare_is_hushed_first() -> void:
	var loud := _row("bang")
	loud.loud = true
	var d := _new([loud])
	d.tick(d.gap(0.0), 0.0, [_p(1, "a")])
	check_eq(hushes, [config.scare_hush_time], "hush first")
	check_eq(fired, [], "not yet")
	d.tick(config.scare_hush_time - 0.5, 0.0, [_p(1, "a")])
	check_eq(fired, [], "silent for scare_hush_time")
	d.tick(0.5, 0.0, [_p(1, "a")])
	check_eq(fired, [["bang", "a", 1]], "then the scare")


func test_the_false_alarm_share() -> void:
	var a := _row("a1")
	a.false_alarm = true
	var b := _row("a2")
	b.false_alarm = true
	var d := _new([a, b, _row("r1"), _row("r2")])
	for i in 2000:
		d.tick(d.gap(0.0), 0.0, [_p(1, "a")])
	var alarms := fired.filter(func(f: Array) -> bool: return f[0].begins_with("a"))
	var share := float(alarms.size()) / fired.size()
	check(absf(share - config.false_alarm_chance) < 0.04, "false alarm share %.3f" % share)


func test_alone_scares_need_a_lone_player() -> void:
	var row := _row("breath")
	row["alone"] = true
	var d := _new([row])
	d.tick(d.gap(0.0), 0.0, [_p(1, "a"), _p(2, "a")])
	check_eq(fired, [], "two in the room")
	d.tick(0.1, 0.0, [_p(1, "a"), _p(2, "b")])
	check_eq(fired.size(), 1, "one alone")


func test_min_dread() -> void:
	var row := _row("late")
	row.min_dread = 0.5
	var d := _new([row])
	d.tick(d.gap(0.4), 0.4, [_p(1, "a")])
	check_eq(fired, [], "below min_dread")
	d.tick(0.1, 0.5, [_p(1, "a")])
	check_eq(fired.size(), 1, "at min_dread")


func test_an_event_scare_plays_only_when_fired() -> void:
	var ev := _row("ev")
	ev.event = true
	ev.cooldown = 30.0
	ev.min_dread = 0.2
	var d := _new([ev, _row("x")])
	d.tick(d.gap(0.0) - 1.0, 0.0, [_p(1, "a")])
	check(not d.fire("ev", 0.1), "below min_dread")
	check(d.fire("ev", 0.2), "fired")
	check_eq(d.last, "ev", "it is the last scare")
	check_eq(d._since, 0.0, "the gap restarts")
	check(not d.fire("ev", 1.0), "cooling down")
	d.tick(d.gap(0.0) - 0.1, 0.0, [_p(1, "a")])
	check_eq(fired, [], "no picked scare right after it")
	d.tick(31.0, 0.0, [_p(1, "a")])
	check_eq(fired, [["x", "a", 1]], "the director never picks it itself")
	ev.chance = 0.0
	check(not d.fire("ev", 1.0), "chance 0 never plays")


func test_the_glimpse_row() -> void:
	var row: Dictionary
	for r: Dictionary in ScareDirector.SCARES:
		if r.id == "glimpse":
			row = r
	var d := _new([row, _row("x")])
	for i in 20:
		d.tick(d.gap(0.2), 0.2, [_p(1, "a")])
	check(not fired.any(func(f: Array) -> bool: return f[0] == "glimpse"), "quiet below 0.3")
	fired.clear()
	var times: Array[float] = []
	var now := 0.0
	for i in 200:
		d.tick(d.gap(0.5), 0.5, [_p(1, "a")])
		now += d.gap(0.5)
		if not fired.is_empty() and fired.back()[0] == "glimpse":
			fired.clear()
			times.append(now)
	check(times.size() > 1, "it plays from 0.3")
	for i in range(1, times.size()):
		check(times[i] - times[i - 1] >= row.cooldown, "its cooldown")
	check(hushes.is_empty(), "quiet: no hush")


func test_refund_puts_back_a_scare_that_could_not_play() -> void:
	var row := _row("g")
	row.cooldown = 1000.0
	var d := _new([row])
	d.tick(d.gap(0.0), 0.0, [_p(1, "a")])
	check_eq(fired.size(), 1, "picked")
	d.refund()
	check_eq(d.last, "", "not last")
	d.tick(0.0, 0.0, [_p(1, "a")])
	check_eq(fired.size(), 2, "picked again at once: no gap, no cooldown")
	d.tick(d.gap(0.0), 0.0, [_p(1, "a")])
	check_eq(fired.size(), 2, "one that played cools down")


func test_the_shipped_table_is_well_formed() -> void:
	for row: Dictionary in ScareDirector.SCARES:
		for key in ["id", "rooms", "min_dread", "cooldown", "weight", "loud", "false_alarm"]:
			check(row.has(key), "%s has %s" % [row.get("id"), key])


func _new(table: Array) -> ScareDirector:
	var g := HouseGraph.new()
	for room in ["a", "b", "c"]:
		g._neighbours[room] = []
	g._add_doorway(Vector3.ZERO, ["a", "b"], false)
	g._add_doorway(Vector3.ZERO, ["b", "c"], false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 45
	var d := ScareDirector.new(config, g, rng, table)
	d.scare.connect(func(id: String, room: String, t: int) -> void: fired.append([id, room, t]))
	d.hush.connect(func(time: float) -> void: hushes.append(time))
	return d


func _row(id: String, rooms: Array = []) -> Dictionary:
	return {
		"id": id,
		"rooms": rooms,
		"min_dread": 0.0,
		"cooldown": 0.0,
		"weight": 1.0,
		"loud": false,
		"false_alarm": false,
	}


func _p(id: int, room: String) -> Dictionary:
	return {"id": id, "room": room, "free": true}
