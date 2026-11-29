extends TestCase


func test_focus_prompt_highlight_and_event() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	var player: Node = main.get_node("Player")
	var hud_prompt: Label = main.get_node("HUD/Prompt")
	var slot: Interactable = main.get_node("Kitchen/OilSlot1")
	var events: Array[StringName] = []
	slot.event.connect(
		func(event_name: StringName, _data: Dictionary) -> void: events.append(event_name)
	)

	await _aim(player, Vector3(-0.6, 0, -2.3), Vector3(-0.6, 0.6, -3.1))
	check(player.focused == slot, "looking at OilSlot1 focuses it")
	check(slot.highlighted, "the focused station is highlighted")
	check_eq(hud_prompt.text, "E: use oil slot 1", "HUD prompt")

	_press(true)
	await tree.process_frame
	_press(false)
	await tree.process_frame
	check_eq(events, [&"used"] as Array[StringName], "E emits event(used) once")

	await _aim(player, Vector3(-2.9, 0, 0), Vector3(-4, 1.6, 0))
	check(player.focused == null, "looking at a wall clears focus")
	check(not slot.highlighted, "looking away clears the highlight")
	check_eq(hud_prompt.text, "", "looking away clears the prompt")
	main.free()


## Stand at `from` and point the camera at `target`, then let physics run.
func _aim(player: Node, from: Vector3, target: Vector3) -> void:
	player.global_position = from
	var camera: Camera3D = player.get_node("Camera")
	var dir := (target - (from + camera.position)).normalized()
	player.rotation.y = atan2(-dir.x, -dir.z)
	camera.rotation.x = asin(dir.y)
	for i in 3:
		await tree.physics_frame
	await tree.process_frame


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = pressed
	Input.parse_input_event(event)
