extends TestCase

# Only the explicit _process calls and the frames awaited move any clock.

var main: Node
var player: Node
var config: GameConfig
var hud: CanvasLayer
var slot1: OilSlot
var causes: Array[StringName] = []


func test_empty_hand_in_free_slot_burns() -> void:
	_spawn()
	check_eq(slot1.prompt_text(player), "Hot oil!", "the prompt warns before the burn")
	slot1.interact(player)
	check_eq(causes, [&"hot_oil"] as Array[StringName], "hot oil burns")
	check_eq(player.stun_left, config.burn_stun_time, "the burn stuns")
	check(slot1.basket == null, "the slot stays free")
	hud._process(0.0)
	check(hud.flash.color.a > 0.0, "the HUD flashes red")
	hud._process(hud.flash_time)
	check_eq(hud.flash.color.a, 0.0, "the flash fades after flash_time")
	main.free()


func test_basket_into_occupied_slot_splashes_and_is_wasted() -> void:
	_spawn()
	slot1.basket = _filled(0.8)
	slot1.basket.lower()
	var cooking := slot1.basket
	var held := _filled(0.8)
	player.held = held
	check_eq(slot1.prompt_text(player), "Slot occupied", "the prompt warns before the splash")
	slot1.interact(player)
	check_eq(causes, [&"splash_occupied"] as Array[StringName], "an occupied slot splashes")
	check(player.held == null, "the burn empties the hand")
	check_eq(held.state, Basket.State.WASTED, "the held basket is wasted")
	check(slot1.basket == cooking, "the cooking basket is untouched")
	main.free()


func test_overfilled_basket_splashes_and_still_cooks() -> void:
	_spawn()
	var over := _filled(1.0)
	player.held = over
	check(slot1.prompt_text(player).contains("splash"), "the prompt warns of the splash")
	slot1.interact(player)
	check_eq(causes, [&"splash_over"] as Array[StringName], "an overfilled basket splashes")
	check(slot1.basket == over and player.held == null, "the basket goes into the oil")
	check_eq(over.state, Basket.State.COOKING, "the overfilled basket still cooks")
	main.free()


func test_full_portion_lowers_without_a_burn() -> void:
	_spawn()
	player.held = _filled(0.8)
	slot1.interact(player)
	check(causes.is_empty(), "a full portion does not splash")
	check_eq(player.stun_left, 0.0, "no stun")
	main.free()


func test_input_ignored_during_stun_and_stun_ends() -> void:
	_spawn()
	var rack: BasketRack = main.get_node("Kitchen/BasketRack")
	player.burn(&"hot_oil")
	rack.interact(player)
	var spare: Basket = player.held
	var drop := InputEventAction.new()
	drop.action = &"drop"
	drop.pressed = true
	player._unhandled_input(drop)
	check(player.held == spare, "Q is ignored during the stun")
	player._process(config.burn_stun_time / 2)
	player._unhandled_input(drop)
	check(player.held == spare, "still stunned halfway through")
	player._process(config.burn_stun_time / 2)
	check_eq(player.stun_left, 0.0, "the stun ends after burn_stun_time")
	player._unhandled_input(drop)
	check(player.held == null, "Q works again after the stun")
	check_eq(spare.state, Basket.State.WASTED, "and wastes the basket")
	main.free()


func test_burn_at_the_chute_releases_before_wasting() -> void:
	_spawn()
	var chute: FryChute = main.get_node("Kitchen/FryChute")
	var stopped: Array[Basket.State] = []
	chute.event.connect(
		func(event_name: StringName, data: Dictionary) -> void:
			if event_name == &"fill_stopped":
				stopped.append(data.basket.state)
	)
	var held := _filled(0.0)
	player.held = held
	player._pressed = chute
	player._process(0.1)
	player.burn(&"hot_oil")
	check_eq(stopped, [Basket.State.FILLED] as Array[Basket.State], "fill_stopped sees the basket")
	check_eq(held.state, Basket.State.WASTED, "then the basket is wasted")
	main.free()


func _spawn() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	player = main.get_node("Player")
	config = main.config
	hud = main.get_node("HUD")
	slot1 = main.get_node("Kitchen/OilSlot1")
	player.burned.connect(func(cause: StringName) -> void: causes.append(cause))


func _filled(amount: float) -> Basket:
	var basket := Basket.new(config)
	basket.add_fill(amount)
	return basket
