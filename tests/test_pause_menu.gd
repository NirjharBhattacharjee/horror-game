extends TestCase

var main: Node
var player: Node
var hud: CanvasLayer


func test_esc_pauses_and_resume_unpauses() -> void:
	_spawn()
	hud._unhandled_input(_action(&"ui_cancel"))
	check(tree.paused, "Esc pauses the tree")
	check(hud.menu.visible, "Esc shows the menu")
	check(not hud.crosshair.visible, "the crosshair hides while paused")
	check_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "Esc frees the mouse")
	await tree.process_frame
	await tree.process_frame
	var buttons: Control = hud.menu.get_child(0)
	var centre := hud.get_viewport().get_visible_rect().get_center()
	check(
		buttons.get_global_rect().get_center().distance_to(centre) < 1.0,
		"the buttons are centred: %s vs %s" % [buttons.get_global_rect(), centre]
	)
	hud.resume()
	check(not tree.paused, "Resume unpauses")
	check(not hud.menu.visible and hud.crosshair.visible, "Resume hides the menu")
	hud._unhandled_input(_action(&"ui_cancel"))
	hud._unhandled_input(_action(&"ui_cancel"))
	check(not tree.paused, "Esc while paused resumes")
	_end()


func test_esc_works_while_stunned() -> void:
	_spawn()
	player.burn(&"hot_oil")
	hud._unhandled_input(_action(&"ui_cancel"))
	check(tree.paused and hud.menu.visible, "Esc opens the menu during the stun")
	_end()


func test_fullscreen_toggle_flips_mode() -> void:
	_spawn()
	var before := DisplayServer.window_get_mode()
	hud._unhandled_input(_action(&"toggle_fullscreen"))
	# The headless display server keeps one mode, so only a real window flips.
	if DisplayServer.get_name() != "headless":
		check(DisplayServer.window_get_mode() != before, "F11 flips the window mode")
	hud.toggle_fullscreen()
	check_eq(DisplayServer.window_get_mode(), before, "toggling twice restores the mode")
	_end()


func test_fullscreen_bindings() -> void:
	var events := InputMap.action_get_events(&"toggle_fullscreen")
	var keys: Array[String] = []
	for event in events:
		keys.append(event.as_text())
	check_eq(keys.size(), 3, "F11, Ctrl+Cmd+F and Alt+Enter: %s" % [keys])


func _spawn() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	player = main.get_node("Player")
	hud = main.get_node("HUD")


func _end() -> void:
	tree.paused = false
	main.free()


func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event
