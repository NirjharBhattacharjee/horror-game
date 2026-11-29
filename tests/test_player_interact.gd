extends TestCase


## Records the hold and release calls the player routes to it.
class Stub:
	extends Interactable
	var holds := 0
	var releases := 0

	func interact_hold(_player: Node, _delta: float) -> void:
		holds += 1

	func interact_release(_player: Node) -> void:
		releases += 1


func test_focus_prompt_highlight_and_event() -> void:
	var main := _spawn_main()
	var player: Node = main.get_node("Player")
	var hud_prompt: Label = main.get_node("HUD/Prompt")
	var rack: Interactable = main.get_node("Kitchen/BasketRack")
	var events: Array[StringName] = []
	rack.event.connect(
		func(event_name: StringName, _data: Dictionary) -> void: events.append(event_name)
	)

	await _aim(player, Vector3(-3.0, 0, -2.3), Vector3(-3.0, 0.6, -3.1))
	check(player.focused == rack, "looking at BasketRack focuses it")
	check(rack.highlighted, "the focused station is highlighted")
	check_eq(hud_prompt.text, "E: take a basket", "HUD prompt")

	_press(true)
	await tree.process_frame
	_press(false)
	await tree.process_frame
	check_eq(events, [&"basket_taken"] as Array[StringName], "E reaches the rack once")

	await _aim(player, Vector3(-2.9, 0, 0), Vector3(-4, 1.6, 0))
	check(player.focused == null, "looking at a wall clears focus")
	check(not rack.highlighted, "looking away clears the highlight")
	check_eq(hud_prompt.text, "", "looking away clears the prompt")
	main.free()


func test_hold_and_release_reach_the_pressed_object() -> void:
	var main := _spawn_main()
	var player: Node = main.get_node("Player")
	var stub := Stub.new()
	stub.position = Vector3(0, 0, -1)
	main.get_node("Kitchen").add_child(stub)

	await _aim(player, Vector3(0, 0, 0.5), Vector3(0, 0.6, -0.6))
	check(player.focused == stub, "looking at the stub focuses it")
	_press(true)
	for i in 3:
		await tree.process_frame
	check(stub.holds > 0, "holding E calls interact_hold")
	check_eq(stub.releases, 0, "no release while E is held")
	_press(false)
	await tree.process_frame
	await tree.process_frame
	check_eq(stub.releases, 1, "releasing E calls interact_release once")
	main.free()


func _spawn_main() -> Node:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	return main


## Stand at `from` and point the camera at `target`, then let physics and the HUD run.
func _aim(player: Node, from: Vector3, target: Vector3) -> void:
	player.global_position = from
	var camera: Camera3D = player.get_node("Camera")
	var dir := (target - (from + camera.position)).normalized()
	player.rotation.y = atan2(-dir.x, -dir.z)
	camera.rotation.x = asin(dir.y)
	for i in 3:
		await tree.physics_frame
	# process_frame fires before nodes' _process, so wait two for the HUD to update.
	await tree.process_frame
	await tree.process_frame


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = pressed
	Input.parse_input_event(event)
