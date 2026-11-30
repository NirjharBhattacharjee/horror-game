extends TestCase

const ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_back",
	&"move_left",
	&"move_right",
	&"interact",
	&"toggle_flashlight",
	&"toggle_fullscreen",
	&"photo",
	&"speak",
]


func test_main_scene_opens_on_the_menu() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	check_eq(path, "res://scenes/main.tscn", "main scene path")
	var main := (load(path) as PackedScene).instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	check_eq(main.name, &"Main", "root name")
	check(main.menu.visible, "the menu shows")
	check(not main.playing, "no game running")
	check_eq(main.port.value, 7777.0, "port field holds the default port")
	main.free()


func test_input_actions() -> void:
	for action in ACTIONS:
		check(InputMap.has_action(action), "input action %s exists" % action)
		check(not InputMap.action_get_events(action).is_empty(), "%s has a key" % action)
