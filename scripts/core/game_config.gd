## Every tunable rule value. The shipped values live in res://config/game_config.tres.
class_name GameConfig
extends Resource

## UDP port the host listens on and clients join. Editable in the menu.
@export var default_port := 7777
## Players in one game, host included.
@export var max_players := 4
## Seconds a join waits for the host before giving up.
@export var join_timeout := 10.0


## Returns one line per problem. A playable config returns none.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if default_port < 1 or default_port > 65535:
		problems.append("default_port must be 1 to 65535, is %d" % default_port)
	if max_players < 1 or max_players > 32:
		problems.append("max_players must be 1 to 32, is %d" % max_players)
	if join_timeout <= 0.0:
		problems.append("join_timeout must be above 0, is %s" % join_timeout)
	return problems
