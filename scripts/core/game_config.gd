## Every tunable rule value. The shipped values live in res://config/game_config.tres.
## Times are in seconds. The README's tuning table lists what each key does.
class_name GameConfig
extends Resource

## Keys that must be above zero.
const POSITIVE_KEYS: Array[StringName] = [
	&"cook_time",
	&"grace_window",
	&"overcook_limit",
	&"order_time_limit",
	&"burn_stun_time",
	&"fill_rate",
	&"first_order_delay",
]

@export var cook_time := 20.0
@export var grace_window := 10.0
@export var overcook_limit := 30.0
@export var fill_min := 0.70
@export var fill_max := 0.90
@export var order_time_limit := 120.0
@export var burn_stun_time := 2.0
@export var fill_rate := 0.4
@export var drain_time := 3.0
@export var first_order_delay := 3.0
@export var second_order_cook_fraction := 0.5


## Seconds in the oil until a basket burns: cook, grace window, then overcook.
func burn_time() -> float:
	return cook_time + grace_window + overcook_limit


## Returns one line per problem. A playable config returns none.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	for key in POSITIVE_KEYS:
		if get(key) <= 0.0:
			problems.append("%s must be above 0, is %s" % [key, get(key)])
	if drain_time < 0.0:
		problems.append("drain_time must not be negative, is %s" % drain_time)
	if not (0.0 < fill_min and fill_min < fill_max and fill_max <= 1.0):
		problems.append(
			(
				"fill zone must satisfy 0 < fill_min < fill_max <= 1, is %s to %s"
				% [fill_min, fill_max]
			)
		)
	if order_time_limit <= cook_time:
		problems.append(
			(
				"order_time_limit (%s) must be longer than cook_time (%s)"
				% [order_time_limit, cook_time]
			)
		)
	if second_order_cook_fraction < 0.0 or second_order_cook_fraction > 1.0:
		problems.append(
			"second_order_cook_fraction must be 0 to 1, is %s" % second_order_cook_fraction
		)
	return problems
