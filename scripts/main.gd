## The scene root. Holds the one GameConfig every scene script reads, and
## refuses to run with an invalid one. Checks in _enter_tree, before any child's
## _ready reads the config.
extends Node3D

@export var config: GameConfig


func _enter_tree() -> void:
	var problems: PackedStringArray = config.validate() if config else ["Main.config is not set"]
	for problem in problems:
		push_error("GameConfig: %s" % problem)
	if not problems.is_empty():
		get_tree().quit(1)
