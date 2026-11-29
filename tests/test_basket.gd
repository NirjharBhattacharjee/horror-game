extends TestCase

const S := Basket.State
const TIMED: Array[Basket.State] = [S.COOKING, S.READY, S.DRAINING]

var cfg := GameConfig.new()


func test_happy_path() -> void:
	var b := Basket.new(cfg)
	var seen := _record(b)
	check_eq(b.state, S.EMPTY, "new basket")
	check(b.add_fill(cfg.fill_min), "add_fill")
	check(b.lower(), "lower")
	b.tick(cfg.cook_time)
	check(b.lift(), "lift")
	check(b.hang(), "hang")
	b.tick(cfg.drain_time)
	check(b.tip(), "tip")
	check(b.salt(), "salt")
	check(b.salted, "salted")
	check(b.scoop(), "scoop")
	check(b.deliver(), "deliver")
	check_eq(b.flaws(), [] as Array[StringName], "flaws")
	check_eq(
		seen,
		[
			[S.EMPTY, S.FILLED],
			[S.FILLED, S.COOKING],
			[S.COOKING, S.READY],
			[S.READY, S.LIFTED],
			[S.LIFTED, S.DRAINING],
			[S.DRAINING, S.DRAINED],
			[S.DRAINED, S.IN_TRAY],
			[S.IN_TRAY, S.BAGGED],
			[S.BAGGED, S.DELIVERED],
		],
		"transitions"
	)


## Every call a state does not allow returns false, changes nothing and fires nothing.
## This also covers DELIVERED and WASTED refusing everything.
func test_refused_calls() -> void:
	var allowed := {
		"add_fill": [S.EMPTY, S.FILLED],
		"lower": [S.FILLED],
		"lift": [S.READY, S.BURNT],
		"hang": [S.LIFTED],
		"tip": [S.DRAINED],
		"salt": [S.IN_TRAY],
		"scoop": [S.IN_TRAY],
		"deliver": [S.BAGGED],
		"waste": S.values().filter(func(s: int) -> bool: return s not in [S.DELIVERED, S.WASTED]),
	}
	for state: int in S.values():
		var refused := 0
		for action: String in allowed:
			if state in allowed[action]:
				continue
			refused += 1
			var b := _basket_in(state)
			var before := _snapshot(b)
			var seen := _record(b)
			var args := [0.1] if action == "add_fill" else []
			var what := "%s in %s" % [action, S.keys()[state]]
			check_eq(b.callv(action, args), false, what)
			check_eq(_snapshot(b), before, what + " changed the basket")
			check_eq(seen, [], what + " fired state_changed")
		check(refused > 0, "%s refuses something" % S.keys()[state])


func test_tick_does_nothing_in_untimed_states() -> void:
	for state: int in S.values():
		if state in TIMED:
			continue
		var b := _basket_in(state)
		var before := _snapshot(b)
		var seen := _record(b)
		b.tick(1000.0)
		check_eq(_snapshot(b), before, "tick in %s" % S.keys()[state])
		check_eq(seen, [], "tick in %s fired state_changed" % S.keys()[state])


func test_waste_from_every_allowed_state() -> void:
	for state: int in S.values():
		if state in [S.DELIVERED, S.WASTED]:
			continue
		var b := _basket_in(state)
		var seen := _record(b)
		check(b.waste(), "waste in %s" % S.keys()[state])
		check_eq(seen, [[state, S.WASTED]], "waste in %s" % S.keys()[state])


func test_fill_clamps_and_tops_up_until_lowered() -> void:
	var b := Basket.new(cfg)
	var seen := _record(b)
	check(b.add_fill(0.5), "first fill")
	check(b.add_fill(0.25), "top up")
	check_eq(b.fill, 0.75, "fill after top up")
	check_eq(b.state, S.FILLED, "still FILLED")
	check_eq(seen, [[S.EMPTY, S.FILLED]], "one transition")
	check(b.add_fill(0.5), "overfill")
	check_eq(b.fill, 1.0, "clamped")
	check_eq(b.portion(), Basket.Portion.OVER, "portion")
	check(b.lower(), "lower")
	check_eq(b.add_fill(0.1), false, "top up after lowering")
	check_eq(b.fill, 1.0, "fill after lowering")
	check_eq(Basket.new(cfg).add_fill(0.0), false, "zero fill")
	check_eq(Basket.new(cfg).add_fill(-0.5), false, "negative fill")


func test_portion_edges() -> void:
	check_eq(_filled(cfg.fill_min).portion(), Basket.Portion.FULL, "exactly fill_min")
	check_eq(_filled(cfg.fill_max).portion(), Basket.Portion.FULL, "exactly fill_max")
	check_eq(_filled(cfg.fill_min - 0.01).portion(), Basket.Portion.SHORT, "below fill_min")
	check_eq(_filled(cfg.fill_max + 0.01).portion(), Basket.Portion.OVER, "above fill_max")


func test_ready_at_exactly_cook_time() -> void:
	var early := _basket_in(S.COOKING)
	early.tick(cfg.cook_time - 0.001)
	check_eq(early.state, S.COOKING, "just before cook_time")
	var b := _basket_in(S.COOKING)
	b.tick(cfg.cook_time)
	check_eq(b.state, S.READY, "at cook_time")


func test_overdone_edge() -> void:
	var on_time := _basket_in(S.COOKING)
	on_time.tick(cfg.cook_time + cfg.grace_window)
	check(on_time.lift(), "lift at the end of grace")
	check_eq(on_time.overdone, false, "lift at exactly cook_time + grace_window")
	var late := _basket_in(S.COOKING)
	late.tick(cfg.cook_time + cfg.grace_window + 0.001)
	check(late.lift(), "late lift")
	check(late.overdone, "lift after grace is overdone")
	check(&"overdone" in late.flaws(), "overdone flaw")


func test_burnt_at_exactly_burn_time() -> void:
	var burn_time := cfg.cook_time + cfg.grace_window + cfg.overcook_limit
	var early := _basket_in(S.COOKING)
	early.tick(burn_time - 0.001)
	check_eq(early.state, S.READY, "just before burn time")
	var b := _basket_in(S.COOKING)
	b.tick(burn_time)
	check_eq(b.state, S.BURNT, "at burn time")


func test_one_large_tick_lands_in_burnt() -> void:
	var b := _basket_in(S.COOKING)
	var seen := _record(b)
	b.tick(10000.0)
	check_eq(b.state, S.BURNT, "state")
	check_eq(seen, [[S.COOKING, S.READY], [S.READY, S.BURNT]], "transitions")


func test_lift_burnt_keeps_it_burnt() -> void:
	var b := _basket_in(S.BURNT)
	var seen := _record(b)
	check_eq(b.lift(), true, "lift on BURNT")
	check_eq(b.state, S.BURNT, "state")
	check_eq(seen, [], "state_changed fired")
	check(b.waste(), "waste after lift")


func test_drain() -> void:
	var b := _basket_in(S.DRAINING)
	b.tick(cfg.drain_time - 0.001)
	check_eq(b.state, S.DRAINING, "just before drain_time")
	b = _basket_in(S.DRAINING)
	b.tick(cfg.drain_time)
	check_eq(b.state, S.DRAINED, "at drain_time")


func test_zero_drain_time_drains_on_next_tick() -> void:
	cfg = GameConfig.new()
	cfg.drain_time = 0.0
	var b := _basket_in(S.DRAINING)
	check_eq(b.state, S.DRAINING, "after hang")
	b.tick(0.016)
	check_eq(b.state, S.DRAINED, "after one tick")


func test_flaws() -> void:
	var b := _filled(cfg.fill_min - 0.1)
	b.lower()
	b.tick(cfg.cook_time + cfg.grace_window + 1.0)
	b.lift()
	check_eq(
		b.flaws(), [&"short_portion", &"unsalted", &"overdone"] as Array[StringName], "every flaw"
	)
	var over := _filled(1.0)
	check_eq(over.flaws(), [&"unsalted"] as Array[StringName], "an OVER portion is not a flaw")


func test_cook_progress() -> void:
	var b := _basket_in(S.COOKING)
	check_eq(b.cook_progress(), 0.0, "start")
	b.tick(cfg.cook_time / 2.0)
	check_eq(b.cook_progress(), 0.5, "half way")
	b.tick(cfg.cook_time / 2.0)
	check_eq(b.cook_progress(), 1.0, "cooked")
	b.tick(cfg.grace_window)
	check_eq(b.cook_progress(), 1.0, "past cooked")


func _filled(amount: float) -> Basket:
	var b := Basket.new(cfg)
	b.add_fill(amount)
	return b


## Drives a new basket to `state` through the public API.
func _basket_in(state: int) -> Basket:
	var b := Basket.new(cfg)
	var burn_time := cfg.cook_time + cfg.grace_window + cfg.overcook_limit
	var steps: Array[Callable] = [
		b.add_fill.bind(cfg.fill_min),
		b.lower,
		b.tick.bind(burn_time if state == S.BURNT else cfg.cook_time),
		b.lift,
		b.hang,
		b.tick.bind(cfg.drain_time),
		b.tip,
		b.scoop,
		b.deliver,
	]
	if state == S.WASTED:
		steps = [b.waste]
	for step in steps:
		if b.state == state:
			break
		step.call()
	check_eq(b.state, state, "setup reaches %s" % S.keys()[state])
	return b


func _record(b: Basket) -> Array:
	var seen := []
	b.state_changed.connect(func(from: int, to: int) -> void: seen.append([from, to]))
	return seen


func _snapshot(b: Basket) -> Array:
	return [b.state, b.fill, b.cook_clock, b.drain_clock, b.salted, b.overdone]
