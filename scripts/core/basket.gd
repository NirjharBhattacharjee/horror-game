## One portion of fries, from the rack to the counter. The container changes
## (basket, tray, carton) but the object stays the same. Time moves only when
## the holder calls tick(delta). Every action returns false and changes nothing
## when the current state does not allow it.
class_name Basket
extends RefCounted

## Fires once per state change, in order. One tick can fire it twice.
signal state_changed(from: State, to: State)

enum State {
	EMPTY,
	FILLED,
	COOKING,
	READY,
	BURNT,
	LIFTED,
	DRAINING,
	DRAINED,
	IN_TRAY,
	BAGGED,
	DELIVERED,
	WASTED,
}
enum Portion { SHORT, FULL, OVER }

# Read these, don't write them: only the methods below move them.
var state := State.EMPTY
var fill := 0.0
## Seconds in the oil. Stops when the basket is lifted or burns.
var cook_clock := 0.0
var drain_clock := 0.0
var salted := false
## Lifted after cook_time + grace_window.
var overdone := false

var _config: GameConfig


func _init(config: GameConfig) -> void:
	_config = config


func tick(delta: float) -> void:
	match state:
		State.COOKING, State.READY:
			cook_clock += delta
			if state == State.COOKING and cook_clock >= _config.cook_time:
				_set_state(State.READY)
			if cook_clock >= _burn_time():
				_set_state(State.BURNT)
		State.DRAINING:
			drain_clock += delta
			if drain_clock >= _config.drain_time:
				_set_state(State.DRAINED)


## Topping up is allowed until the basket is lowered. Clamps at a full basket.
func add_fill(amount: float) -> bool:
	if amount <= 0.0 or state not in [State.EMPTY, State.FILLED]:
		return false
	fill = minf(fill + amount, 1.0)
	_set_state(State.FILLED)
	return true


func lower() -> bool:
	return _move(State.FILLED, State.COOKING)


## On a BURNT basket this succeeds and changes nothing: it can only be wasted.
func lift() -> bool:
	if state == State.BURNT:
		return true
	if state != State.READY:
		return false
	overdone = cook_clock > _config.cook_time + _config.grace_window
	_set_state(State.LIFTED)
	return true


func hang() -> bool:
	return _move(State.LIFTED, State.DRAINING)


func tip() -> bool:
	return _move(State.DRAINED, State.IN_TRAY)


func salt() -> bool:
	if state != State.IN_TRAY:
		return false
	salted = true
	return true


func scoop() -> bool:
	return _move(State.IN_TRAY, State.BAGGED)


func deliver() -> bool:
	return _move(State.BAGGED, State.DELIVERED)


func waste() -> bool:
	if state in [State.DELIVERED, State.WASTED]:
		return false
	_set_state(State.WASTED)
	return true


func portion() -> Portion:
	if fill < _config.fill_min:
		return Portion.SHORT
	if fill > _config.fill_max:
		return Portion.OVER
	return Portion.FULL


func flaws() -> Array[StringName]:
	var found: Array[StringName] = []
	if portion() == Portion.SHORT:
		found.append(&"short_portion")
	if not salted:
		found.append(&"unsalted")
	if overdone:
		found.append(&"overdone")
	return found


## 0 to 1 over the cook. Stays at 1 once cooked.
func cook_progress() -> float:
	return clampf(cook_clock / _config.cook_time, 0.0, 1.0)


func _burn_time() -> float:
	return _config.cook_time + _config.grace_window + _config.overcook_limit


func _move(from: State, to: State) -> bool:
	if state != from:
		return false
	_set_state(to)
	return true


func _set_state(to: State) -> void:
	if to == state:
		return
	var from := state
	state = to
	state_changed.emit(from, to)
