## The Night rule object, ticked by hand.
extends TestCase

var config: GameConfig = preload("res://config/game_config.tres")


func _night() -> Night:
	return Night.new(config, 1, {"seal": 2, "salt": 1, "photo": 0})


func test_objectives_count_up_and_down() -> void:
	var night := _night()
	check_eq(night.objectives.size(), 2, "an objective that needs none is left out")
	night.progress("seal", 1)
	check_eq(night.objectives[0].done, 1, "seal up")
	night.progress("seal", 5)
	check_eq(night.objectives[0].done, 2, "never past need")
	night.progress("seal", -1)
	check_eq(night.objectives[0].done, 1, "seal down")
	night.progress("salt", -3)
	check_eq(night.objectives[1].done, 0, "never below zero")
	night.progress("clues", 1)
	check_eq(night.state, Night.State.ACTIVE, "an unknown id does nothing")


func test_leaving_only_when_all_done_and_back() -> void:
	var night := _night()
	night.progress("seal", 2)
	check_eq(night.state, Night.State.ACTIVE, "salt still to do")
	night.progress("salt", 1)
	check_eq(night.state, Night.State.LEAVING, "all done")
	night.progress("salt", -1)
	check_eq(night.state, Night.State.ACTIVE, "a line burnt away")
	check_eq(Night.new(config, 1, {}).state, Night.State.LEAVING, "nothing to do")


func test_won_after_exactly_gather_time_in_the_entrance() -> void:
	var night := _night()
	night.progress("seal", 2)
	night.progress("salt", 1)
	night.tick(2.0, 2, 2)
	night.tick(0.5, 2, 1)
	check_eq(night.state, Night.State.LEAVING, "someone stepped out")
	night.tick(2.0, 2, 2)
	check_eq(night.state, Night.State.LEAVING, "the countdown started again")
	night.tick(0.5, 2, 2)
	check_eq(night.state, Night.State.LEAVING, "2.5 s is short")
	night.tick(0.5, 2, 2)
	check_eq(night.state, Night.State.WON, "won at exactly gather_time")
	night.tick(1.0, 0, 0)
	check_eq(night.state, Night.State.WON, "nothing changes after the end")


func test_gathering_does_not_count_while_active() -> void:
	var night := _night()
	night.tick(10.0, 1, 1)
	night.progress("seal", 2)
	night.progress("salt", 1)
	night.tick(1.0, 1, 1)
	check_eq(night.state, Night.State.LEAVING, "time spent before leaving does not count")


func test_lost_when_nobody_stands() -> void:
	var night := _night()
	night.tick(1.0, 0, 0)
	check_eq(night.state, Night.State.LOST, "nobody standing")
	night.progress("seal", 1)
	check_eq(night.objectives[0].done, 0, "nothing changes after the end")


func test_dread_rises_by_time_and_objective_up_to_the_cap() -> void:
	var night := _night()
	check_eq(night.dread, float(config.dread_starts[0]), "starts at the night's start")
	night.tick(10.0, 1, 0)
	check(is_equal_approx(night.dread, config.dread_rate * 10.0), "by time")
	night.progress("seal", 1)
	var want := config.dread_rate * 10.0 + config.dread_per_objective
	check(is_equal_approx(night.dread, want), "by objective")
	night.progress("seal", -1)
	check(is_equal_approx(night.dread, want), "undoing does not lower it")
	night.tick(100000.0, 1, 0)
	check_eq(night.dread, float(config.dread_caps[0]), "stops at the cap")


func test_night_two_has_clues_and_its_own_dread() -> void:
	var night := Night.new(config, 2, {"clues": 3})
	check_eq(night.objectives, [{"id": "clues", "need": 3, "done": 0}], "the clues objective")
	check_eq(night.dread, float(config.dread_starts[1]), "night 2's starting dread")
	check_eq(night.cap(), float(config.dread_caps[1]), "night 2's cap")
	night.tick(1000.0, 1, 0)
	check_eq(night.dread, night.cap(), "dread stops at the cap")
	night.progress("clues", 3)
	check_eq(night.state, Night.State.LEAVING, "every clue read")


func _rite() -> Night:
	return Night.new(config, 3, {"ring": 1, "candles": 5, "hatch": 1, "speak": 1})


func test_rite_objectives_unlock_in_order() -> void:
	var night := _rite()
	var ids: Array = night.objectives.map(func(o: Dictionary) -> String: return o.id)
	check_eq(ids, ["ring", "candles", "hatch", "speak"], "night 3's objectives")
	check(night.unlocked("ring") and not night.unlocked("candles"), "only the ring at first")
	night.progress("candles", 1)
	night.progress("hatch", 1)
	check_eq(night.objectives[1].done + night.objectives[2].done, 0, "locked ones do not move")
	night.progress("ring", 1)
	night.progress("candles", 4)
	check(not night.unlocked("hatch"), "four candles are not enough")
	night.progress("candles", 1)
	night.progress("hatch", 1)
	check(night.done("hatch") and night.unlocked("speak"), "then the hatch, then speak")
	check(Night.new(config, 1, {"seal": 1, "salt": 1}).unlocked("salt"), "night 1 has no order")


func test_rite_speak_needs_everyone_unbroken() -> void:
	var night := _rite()
	night.tick(config.rite_speak_time, 2, 0, 2)
	check(not night.done("speak"), "speaking before the hatch does nothing")
	for id: String in ["ring", "candles", "hatch"]:
		night.progress(id, 5)
	night.tick(config.rite_speak_time, 2, 0, 1)
	check(not night.done("speak"), "one of two is not everyone")
	night.tick(config.rite_speak_time - 1.0, 2, 0, 2)
	night.tick(0.1, 2, 0, 1)
	night.tick(1.0, 2, 0, 2)
	check(not night.done("speak"), "a broken hold starts again")
	night.tick(config.rite_speak_time - 1.0, 2, 0, 2)
	check(night.done("speak"), "a full unbroken hold")
	check_eq(night.state, Night.State.LEAVING, "then leave")


func test_forfeit_by_walking_out_before_the_hatch() -> void:
	var night := _rite()
	night.tick(config.gather_time - 0.5, 2, 0, 0, 2)
	night.tick(0.5, 2, 0, 0, 1)
	check_eq(night.state, Night.State.ACTIVE, "someone went back in")
	night.tick(config.gather_time, 2, 0, 0, 2)
	check_eq(night.state, Night.State.FORFEIT, "everyone walked out")
	check(night.finished(), "the run is over")
	var opened := _rite()
	for id: String in ["ring", "candles", "hatch"]:
		opened.progress(id, 5)
	opened.tick(config.gather_time * 2.0, 2, 0, 0, 2)
	check_eq(opened.state, Night.State.ACTIVE, "too late once the hatch is open")
	var first := Night.new(config, 1, {"seal": 1})
	first.tick(config.gather_time * 2.0, 1, 0, 0, 1)
	check_eq(first.state, Night.State.ACTIVE, "only on the rite night")
