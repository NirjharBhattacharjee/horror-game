## Hands push out between the storage room's bare studs, hold, and pull back.
extends Scare

@export var out_time := 0.25
@export var hold_time := 1.0

## Seconds since it played, below zero when it is not playing.
var _t := -1.0

@onready var hands: Node3D = $Hands


func _ready() -> void:
	reset()


func play(_target: Node3D) -> void:
	_t = 0.0
	hands.visible = true
	_reach(0.0)
	sound(&"stinger_hit", global_position)


func reset() -> void:
	_t = -1.0
	hands.visible = false


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	var total := out_time * 2.0 + hold_time
	if _t >= total:
		reset()
		return
	_reach(clampf(minf(_t, total - _t) / out_time, 0.0, 1.0))


## The arms grow out of the wall (local +x) as `amount` goes from 0 to 1.
func _reach(amount: float) -> void:
	hands.scale.x = maxf(amount, 0.01)
