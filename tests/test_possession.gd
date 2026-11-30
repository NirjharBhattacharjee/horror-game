## The Possession rule object, moved by tick() alone.
extends TestCase

var config: GameConfig = preload("res://config/game_config.tres")
var events: Array = []


func test_one_dragger_frees_in_exactly_drag_down_time() -> void:
	var p := _new()
	p.tick(config.drag_down_time - 0.5, 1)
	check(not p.ended, "not yet")
	p.tick(0.5, 1)
	check_eq(events, [[&"freed", &"dragged"]], "freed by dragging")


func test_two_draggers_are_twice_as_fast_and_a_third_adds_nothing() -> void:
	var two := _new()
	two.tick(1.0, 2)
	var three := _new()
	three.tick(1.0, 3)
	check(is_equal_approx(two.progress, 2.0 / config.drag_down_time), "two count double")
	check_eq(three.progress, two.progress, "a third adds nothing")
	two.tick(config.drag_down_time / 2.0 - 1.0, 2)
	check(two.ended, "two free in half the time")


func test_progress_decays_and_never_goes_below_zero() -> void:
	var p := _new()
	p.tick(1.0, 1)
	var before := p.progress
	p.tick(1.0, 0)
	check(is_equal_approx(p.progress, before - config.rescue_decay), "decays by rescue_decay")
	p.tick(config.fling_interval - 2.5, 0)
	check_eq(p.progress, 0.0, "stops at 0")


func test_struggle_stops_at_the_cap_with_a_teammate_free() -> void:
	var p := _new()
	for i in 100:
		p.struggle(true)
	check_eq(p.progress, config.struggle_cap, "capped")
	check(not p.ended, "not freed")
	p.tick(1.0, 1)
	var dragged := p.progress
	p.struggle(true)
	check_eq(p.progress, dragged, "struggling cannot lift past the cap")


func test_struggle_alone_reaches_one() -> void:
	var p := _new()
	var presses := 0
	while not p.ended and presses < 100:
		p.struggle(false)
		presses += 1
	check_eq(events, [[&"freed", &"struggled"]], "freed by struggling")
	check(presses <= ceili(1.0 / config.struggle_step) + 1, "in about 1 / struggle_step presses")


func test_a_struggle_skips_that_ticks_decay() -> void:
	var p := _new()
	p.struggle(false)
	p.tick(0.3, 0)
	check_eq(p.progress, config.struggle_step, "no decay on a tick with a struggle")
	p.tick(0.1, 0)
	check(p.progress < config.struggle_step, "decays again on a quiet tick")


func test_fling_keeps_a_share_and_comes_every_interval() -> void:
	var p := _new()
	p.tick(config.fling_interval - 1.0, 0)
	p.tick(1.0, 1)
	check_eq(events, [[&"flung"]], "flung at fling_interval")
	var dragged := 1.0 / config.drag_down_time
	check(is_equal_approx(p.progress, dragged * config.fling_keep), "keeps fling_keep")
	p.tick(config.fling_interval - 0.5, 0)
	check_eq(events.size(), 1, "not again before the interval")
	p.tick(0.5, 0)
	check_eq(events.size(), 2, "again after another interval")


func test_salt_and_name_free_at_once() -> void:
	var a := _new()
	a.salt()
	var b := _new()
	b.say_name()
	check_eq(events, [[&"freed", &"salted"], [&"freed", &"named"]], "salted, then named")


func test_taken_at_exactly_the_time_limit() -> void:
	var p := _new()
	p.tick(config.possession_time_limit - 0.5, 0)
	check(not events.has([&"taken"]), "not before")
	p.tick(0.5, 0)
	check(events.has([&"taken"]), "taken at the limit")
	check(p.ended, "ended")


func test_nothing_changes_after_it_ends() -> void:
	var p := _new()
	p.salt()
	events.clear()
	p.tick(config.possession_time_limit * 2, 2)
	p.struggle(false)
	p.salt()
	p.say_name()
	check_eq(events, [], "no more signals")
	check_eq(p.progress, 1.0, "progress stays")


func _new() -> Possession:
	var p := Possession.new(config)
	p.flung.connect(func() -> void: events.append([&"flung"]))
	p.freed.connect(func(how: StringName) -> void: events.append([&"freed", how]))
	p.taken.connect(func() -> void: events.append([&"taken"]))
	return p
