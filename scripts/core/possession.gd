## One victim's ordeal: rescue `progress` from 0 to 1, `time_left` until they are
## dropped, and a fling clock. Moves only on `tick`; ends once, with `freed(how)`
## (`dragged`, `struggled`, `salted`, `named`) or `taken`, and then ignores every call.
class_name Possession
extends RefCounted

signal flung
signal freed(how: StringName)
signal taken

## Float slack for "reached 1" and "ran out", so steps that sum to the limit land on it.
const EPSILON := 1e-6

var progress := 0.0
var time_left: float
var ended := false

var _config: GameConfig
var _fling_left: float
## The victim struggled since the last tick, so progress does not decay this tick.
var _struggled := false


func _init(config: GameConfig) -> void:
	_config = config
	time_left = config.possession_time_limit
	_fling_left = config.fling_interval


## `draggers`: rescuers holding on this frame. Only `max_draggers` of them count.
func tick(delta: float, draggers: int) -> void:
	if ended:
		return
	if draggers > 0:
		progress += mini(draggers, _config.max_draggers) * delta / _config.drag_down_time
	elif not _struggled:
		progress = maxf(progress - _config.rescue_decay * delta, 0.0)
	_struggled = false
	if progress >= 1.0 - EPSILON:
		_free(&"dragged")
		return
	_fling_left -= delta
	while _fling_left <= EPSILON:
		_fling_left += _config.fling_interval
		progress *= _config.fling_keep
		flung.emit()
	time_left -= delta
	if time_left <= EPSILON:
		time_left = 0.0
		ended = true
		taken.emit()


## The victim fights back. Alone it cannot lift progress past `struggle_cap`
## while a teammate is free to help; with nobody free the cap is 1.0 (solo).
func struggle(teammate_free: bool) -> void:
	if ended:
		return
	_struggled = true
	var cap := _config.struggle_cap if teammate_free else 1.0
	if progress < cap:
		progress = minf(progress + _config.struggle_step, cap)
	if progress >= 1.0 - EPSILON:
		_free(&"struggled")


func salt() -> void:
	if not ended:
		_free(&"salted")


func say_name() -> void:
	if not ended:
		_free(&"named")


func _free(how: StringName) -> void:
	progress = 1.0
	ended = true
	freed.emit(how)
