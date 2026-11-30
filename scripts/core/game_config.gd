## Every tunable rule value. The shipped values live in res://config/game_config.tres.
## Times are in seconds, distances in metres, dread and shares are fractions (0 to 1).
class_name GameConfig
extends Resource

## Keys that must be above zero.
const POSITIVE: Array[StringName] = [
	&"join_timeout",
	&"gather_time",
	&"seal_time",
	&"hatch_open_time",
	&"salt_time",
	&"photo_cooldown",
	&"clue_read_time",
	&"candle_light_time",
	&"rite_speak_time",
	&"occupant_move_interval",
	&"occupant_stalk_interval",
	&"salt_delay",
	&"possession_cooldown_max",
	&"possession_cooldown_min",
	&"possession_windup",
	&"occupant_recover_time",
	&"scare_gap_max",
	&"scare_gap_min",
	&"scare_hush_time",
	&"possession_time_limit",
	&"drag_down_time",
	&"fling_interval",
	&"name_speak_time",
	&"name_range",
	&"name_cooldown",
	&"revive_time",
	&"salt_bag_charges",
	&"max_draggers",
]

## Keys that must lie in 0 to 1.
const FRACTIONS: Array[StringName] = [
	&"dread_rate",
	&"dread_per_objective",
	&"possession_min_dread",
	&"false_alarm_chance",
	&"rescue_decay",
	&"struggle_step",
	&"struggle_cap",
	&"fling_keep",
]

## UDP port the host listens on and clients join. Editable in the menu.
@export var default_port := 7777
## Players in one game, host included.
@export var max_players := 4
## Seconds a join waits for the host before giving up.
@export var join_timeout := 10.0

@export_group("Night")
## How long everyone standing must be in the entrance to leave.
@export var gather_time := 3.0
## Dread gained per second.
@export var dread_rate := 0.004
## Dread gained per objective step.
@export var dread_per_objective := 0.03
## Dread at the start of each night, one entry per night.
@export var dread_starts := PackedFloat32Array([0.0, 0.3, 0.6])
## The most dread each night allows, one entry per night.
@export var dread_caps := PackedFloat32Array([0.5, 0.8, 1.0])

@export_group("Crew")
## Hold to seal a cabinet.
@export var seal_time := 2.0
## Hold to open the hatch on night 3.
@export var hatch_open_time := 2.0
## Hold to lay a salt line.
@export var salt_time := 1.5
## Salt charges the supply crate gives per refill.
@export var salt_bag_charges := 4
## Time between camera flashes.
@export var photo_cooldown := 2.0
## Hold to read a clue.
@export var clue_read_time := 3.0
## Hold to set and light a candle.
@export var candle_light_time := 1.5
## How long everyone standing holds speak for the rite.
@export var rite_speak_time := 8.0

@export_group("Occupant")
## Time between roaming steps.
@export var occupant_move_interval := 20.0
## Time per room while stalking.
@export var occupant_stalk_interval := 6.0
## Extra time to cross a salted doorway, which burns the line.
@export var salt_delay := 8.0
## No possession below this dread.
@export var possession_min_dread := 0.4
## Gap between possessions at dread 0.
@export var possession_cooldown_max := 120.0
## Gap between possessions at dread 1.
@export var possession_cooldown_min := 45.0
## Warning time in the room before it takes someone.
@export var possession_windup := 5.0
## Time out of play after being driven off.
@export var occupant_recover_time := 30.0

@export_group("Scares")
## Gap between scares at dread 0.
@export var scare_gap_max := 50.0
## Gap between scares at dread 1.
@export var scare_gap_min := 15.0
## Silence before a loud scare.
@export var scare_hush_time := 3.0
## Share of picks that are false alarms.
@export var false_alarm_chance := 0.3

@export_group("Possession")
## Time until the victim is dropped, down.
@export var possession_time_limit := 40.0
## Time for one uninterrupted rescuer to drag the victim down.
@export var drag_down_time := 5.0
## Rescuers that count.
@export var max_draggers := 2
## Progress lost per second with nobody dragging.
@export var rescue_decay := 0.1
## Progress per struggle press.
@export var struggle_step := 0.04
## The most struggling alone can fill while a teammate is standing.
@export var struggle_cap := 0.5
## Time between flings.
@export var fling_interval := 9.0
## Share of progress kept after a fling.
@export var fling_keep := 0.5
## Hold speak this long to say the name.
@export var name_speak_time := 2.0
## How close the speaker must be to the victim.
@export var name_range := 8.0
## Time before the crew can say the name again.
@export var name_cooldown := 30.0
## Hold to revive a downed player.
@export var revive_time := 4.0


## Returns one line per problem. A playable config returns none.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if default_port < 1 or default_port > 65535:
		problems.append("default_port must be 1 to 65535, is %d" % default_port)
	if max_players < 1 or max_players > 32:
		problems.append("max_players must be 1 to 32, is %d" % max_players)
	for key in POSITIVE:
		if get(key) <= 0:
			problems.append("%s must be above 0, is %s" % [key, get(key)])
	for key in FRACTIONS:
		if get(key) < 0.0 or get(key) > 1.0:
			problems.append("%s must be 0 to 1, is %s" % [key, get(key)])
	if dread_starts.is_empty() or dread_starts.size() != dread_caps.size():
		problems.append("dread_starts and dread_caps need one entry per night each")
	for night in mini(dread_starts.size(), dread_caps.size()):
		var start := dread_starts[night]
		var cap := dread_caps[night]
		if start < 0.0 or cap > 1.0 or start > cap:
			problems.append("night %d dread must be 0 <= start <= cap <= 1" % (night + 1))
	if possession_cooldown_min > possession_cooldown_max:
		problems.append("possession_cooldown_min must not exceed possession_cooldown_max")
	if scare_gap_min > scare_gap_max:
		problems.append("scare_gap_min must not exceed scare_gap_max")
	return problems
