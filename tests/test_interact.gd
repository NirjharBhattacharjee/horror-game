## Networked interaction on the offline peer: the player is peer 1's, which is
## also the host, so a completed use goes through the RPC to handle_request.
extends TestCase

const PROBE := preload("res://tests/fixtures/probe_interactable.gd")

var view: SubViewport
var player: Player
var probe: Interactable


func test_press_uses_once_through_the_host() -> void:
	await _setup()
	player.focused = probe
	player.press_interact()
	check_eq(probe.uses, 1, "a press sends one request and the host uses it")
	player.release_interact()
	_teardown()


func test_hold_sends_one_request_when_it_completes() -> void:
	await _setup()
	probe.hold = 2.0
	player.focused = probe
	player.press_interact()
	probe.interact_hold(player, 1.0)
	check_eq(probe.uses, 0, "half a hold does nothing")
	check_eq(probe.hold_fraction(), 0.5, "progress ring at half")
	probe.interact_hold(player, 1.0)
	check_eq(probe.uses, 1, "a full hold uses it")
	probe.interact_hold(player, 5.0)
	check_eq(probe.uses, 1, "holding on does not repeat")
	player.release_interact()
	check_eq(probe.hold_fraction(), 0.0, "release resets the hold")
	player.press_interact()
	probe.interact_hold(player, 2.0)
	check_eq(probe.uses, 2, "a new hold uses it again")
	_teardown()


func test_hold_does_not_progress_while_refused() -> void:
	await _setup()
	probe.hold = 1.0
	probe.allowed = false
	player.focused = probe
	player.press_interact()
	probe.interact_hold(player, 2.0)
	check_eq(probe.hold_fraction(), 0.0, "no progress while can_use is false")
	check_eq(probe.uses, 0, "not used")
	_teardown()


func test_host_refuses_another_peers_request() -> void:
	await _setup()
	check_eq(player.handle_request(2, probe), "not yours", "peer 2 asking for player 1")
	check_eq(probe.uses, 0, "not used")
	check_eq(player.handle_request(1, probe), "", "the owner is allowed")
	check_eq(probe.uses, 1, "used once")
	_teardown()


func test_host_refuses_a_player_who_is_not_free() -> void:
	await _setup()
	for state: Player.State in [Player.State.POSSESSED, Player.State.DOWN]:
		player.state = state
		check_eq(player.handle_request(1, probe), "not free", "state %d" % state)
	player.state = Player.State.FREE
	player.focused = probe
	player.state = Player.State.DOWN
	player.press_interact()
	check_eq(probe.uses, 0, "a downed player cannot use anything")
	_teardown()


func test_host_refuses_out_of_reach() -> void:
	await _setup()
	probe.global_position = player.head.global_position + Vector3(0, 0, -10)
	check_eq(player.handle_request(1, probe), "out of reach", "10 m away")
	check_eq(player.handle_request(1, null), "nothing there", "no target")
	probe.allowed = false
	probe.global_position = player.head.global_position + Vector3(0, 0, -1)
	check_eq(player.handle_request(1, probe), "refused", "the target says no")
	check_eq(probe.uses, 0, "never used")
	_teardown()


func test_host_refuses_through_a_wall() -> void:
	await _setup()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(2, 3, 0.1)
	wall.add_child(shape)
	view.add_child(wall)
	wall.global_position = Vector3(0, 1.5, -0.6)
	await tree.physics_frame
	check_eq(player.handle_request(1, probe), "out of reach", "a wall in between")
	wall.collision_layer = 2  # where a teammate's Rescue handle lives
	await tree.physics_frame
	check_eq(player.handle_request(1, probe), "", "a teammate's handle does not block")
	wall.free()
	await tree.physics_frame
	check_eq(player.handle_request(1, probe), "", "seen once the wall is gone")
	var prop := Interactable.new()  # a candle, cabinet or crate in between
	prop.size = Vector3(2, 3, 0.1)
	view.add_child(prop)
	prop.global_position = Vector3(0, 0, -0.6)
	await tree.physics_frame
	check_eq(player.handle_request(1, probe), "", "a prop does not block")
	probe.collision_layer = 2  # aiming at a downed teammate's Rescue handle...
	prop.collision_layer = 2  # ...past a third player's handle
	await tree.physics_frame
	check_eq(player.handle_request(1, probe), "", "another handle does not block")
	probe.collision_layer = Interactable.LAYER
	prop.free()
	check_eq(probe.collision_layer, Interactable.LAYER, "props live on their own layer")
	check(player.collision_mask & Interactable.LAYER, "players still bump into props")
	check(player.ray.collision_mask & Interactable.LAYER, "and aim at them")
	_teardown()


func test_freed_focus_and_press_are_dropped() -> void:
	await _setup()
	player.focused = probe
	player.press_interact()
	probe.free()
	player._process(0.1)
	check(player.focused == null, "a freed focus is cleared")
	player.press_interact()
	player.release_interact()
	_teardown()


func test_crosshair_focuses_highlights_and_prompts() -> void:
	await _setup()
	await tree.physics_frame
	await tree.physics_frame
	await tree.process_frame
	check(player.focused == probe, "the probe in front is focused")
	check(probe.highlighted, "and highlighted")
	check_eq(player.prompt.text, "E: use probe", "prompt shown")
	probe.global_position += Vector3(0, 0, -5)
	await tree.physics_frame
	await tree.physics_frame
	check(player.focused == null, "out of reach loses focus")
	check(not probe.highlighted, "and the highlight")
	_teardown()


func test_controlled_player_goes_to_the_pin() -> void:
	await _setup()
	player.press_interact()
	var start := player.global_position
	player.set_controlled(true)
	player.pin_to(start + Vector3(0, 0.5, 0))
	for i in 3:
		player._physics_process(1.0)
	check(player.global_position.is_equal_approx(start + Vector3(0, 0.5, 0)), "at the pin")
	player.set_controlled(false)
	check(not player.controlled, "control handed back")
	_teardown()


## Peer 1's player in its own 3D world, facing -z, with a probe 1.2 m in front.
func _setup() -> void:
	view = SubViewport.new()
	view.own_world_3d = true
	tree.root.add_child(view)
	player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.name = "1"
	view.add_child(player)
	probe = PROBE.new()
	probe.label = "probe"
	probe.size = Vector3(0.6, 3.0, 0.6)
	view.add_child(probe)
	probe.global_position = Vector3(0, 0, -1.2)
	await tree.process_frame


func _teardown() -> void:
	view.free()
