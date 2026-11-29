extends TestCase

const ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_back",
	&"move_left",
	&"move_right",
	&"interact",
	&"drop",
	&"restart",
]


func test_main_scene_root() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	check_eq(path, "res://scenes/main.tscn", "main scene path")
	var main := (load(path) as PackedScene).instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	check(main is Node3D, "root is a Node3D")
	check_eq(main.name, &"Main", "root name")
	main.free()


func test_input_actions() -> void:
	for action in ACTIONS:
		check(InputMap.has_action(action), "input action %s exists" % action)
		check(not InputMap.action_get_events(action).is_empty(), "%s has a key" % action)
