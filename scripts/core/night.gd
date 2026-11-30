## One night's rules: its objectives, dread and state. Moves only on `tick`.
## ACTIVE until every objective is done, then LEAVING; LEAVING goes back to
## ACTIVE when one is undone, and to WON once everyone standing has been in the
## entrance for `gather_time`. Nobody standing is LOST.
class_name Night
extends RefCounted

enum State { ACTIVE, LEAVING, WON, LOST }

## 1-based.
var number := 1
## [{"id": String, "need": int, "done": int}], in HUD order.
var objectives: Array = []
var dread := 0.0
var state := State.ACTIVE

var _config: GameConfig
var _gathered := 0.0


## `needs` maps each objective id to how many it takes, in order. An objective
## that needs none is left out.
func _init(config: GameConfig, night: int, needs: Dictionary) -> void:
	_config = config
	number = night
	dread = config.dread_starts[night - 1]
	for id: String in needs:
		if needs[id] > 0:
			objectives.append({"id": id, "need": needs[id], "done": 0})
	_update_state()


func cap() -> float:
	return _config.dread_caps[number - 1]


func finished() -> bool:
	return state == State.WON or state == State.LOST


## Moves objective `id` by `amount`, down as well as up. Unknown ids do nothing.
func progress(id: String, amount: int) -> void:
	if finished():
		return
	for objective: Dictionary in objectives:
		if objective.id == id:
			var before: int = objective.done
			objective.done = clampi(before + amount, 0, objective.need)
			if objective.done > before:
				_raise(_config.dread_per_objective * (objective.done - before))
	_update_state()


## `standing`: players not down; `in_entrance`: how many free players stand in the entrance.
func tick(delta: float, standing: int, in_entrance: int) -> void:
	if finished():
		return
	if standing == 0:
		state = State.LOST
		return
	_raise(_config.dread_rate * delta)
	if state == State.LEAVING and in_entrance >= standing:
		_gathered += delta
		if _gathered >= _config.gather_time:
			state = State.WON
	else:
		_gathered = 0.0


func _raise(amount: float) -> void:
	dread = minf(dread + amount, cap())


func _update_state() -> void:
	if finished():
		return
	var all_done := true
	for objective: Dictionary in objectives:
		all_done = all_done and objective.done >= objective.need
	if not all_done:
		_gathered = 0.0
	state = State.LEAVING if all_done else State.ACTIVE
