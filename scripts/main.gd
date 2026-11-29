## The scene root. Holds the one GameConfig every scene script reads. With an
## invalid one it logs the problems first, then quits. Checks in _enter_tree,
## before any child's _ready reads the config. R reloads the scene at any time.
extends Node3D

@export var config: GameConfig


func _enter_tree() -> void:
	var problems: PackedStringArray = config.validate() if config else ["Main.config is not set"]
	for problem in problems:
		push_error("GameConfig: %s" % problem)
	if not problems.is_empty():
		get_tree().quit(1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		get_tree().reload_current_scene()
