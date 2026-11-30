## One night's rules: its objectives, dread and state. Moves only on `tick`.
## ACTIVE until every objective is done, then LEAVING; LEAVING goes back to
## ACTIVE when one is undone, and to WON once everyone standing has been in the
## entrance for `gather_time`. Nobody standing is LOST.
## On the rite night the objectives unlock in order, `speak` is done by everyone
## standing holding speak in the living room for `rite_speak_time`, and everyone
## standing out in the front yard for `gather_time` before the hatch is open is FORFEIT.
class_name Night
extends RefCounted

enum State { ACTIVE, LEAVING, WON, LOST, FORFEIT }

## The last night: the rite.
const RITE_NIGHT := 3

## 1-based.
var number := 1
## [{"id": String, "need": int, "done": int}], in HUD order.
var objectives: Array = []
var dread := 0.0
var state := State.ACTIVE

var _config: GameConfig
var _gathered := 0.0
var _spoken := 0.0
var _outside := 0.0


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
	return state in [State.WON, State.LOST, State.FORFEIT]


func done(id: String) -> bool:
	for objective: Dictionary in objectives:
		if objective.id == id:
			return objective.done >= objective.need
	return false


## Whether objective `id` exists and may move up: on the rite night, only once
## every objective before it is done.
func unlocked(id: String) -> bool:
	for objective: Dictionary in objectives:
		if objective.id == id:
			return true
		if number == RITE_NIGHT and objective.done < objective.need:
			return false
	return false


## Moves objective `id` by `amount`, down as well as up. Unknown or locked ids do nothing.
func progress(id: String, amount: int) -> void:
	if finished() or (amount > 0 and not unlocked(id)):
		return
	for objective: Dictionary in objectives:
		if objective.id == id:
			var before: int = objective.done
			objective.done = clampi(before + amount, 0, objective.need)
			if objective.done > before:
				_raise(_config.dread_per_objective * (objective.done - before))
	_update_state()


## `standing`: players not down; `in_entrance`: how many free players stand in the entrance;
## `speaking`: free players holding speak in the living room; `outside`: free players in
## the front yard.
func tick(delta: float, standing: int, in_entrance: int, speaking := 0, outside := 0) -> void:
	if finished():
		return
	if standing == 0:
		state = State.LOST
		return
	_raise(_config.dread_rate * delta)
	if unlocked("speak") and not done("speak") and speaking >= standing:
		_spoken += delta
		if _spoken >= _config.rite_speak_time:
			progress("speak", 1)
	else:
		_spoken = 0.0
	if number == RITE_NIGHT and not done("hatch") and outside >= standing:
		_outside += delta
		if _outside >= _config.gather_time:
			state = State.FORFEIT
			return
	else:
		_outside = 0.0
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
