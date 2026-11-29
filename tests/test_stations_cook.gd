extends TestCase

var main: Node
var player: Node
var config: GameConfig
var events: Array[StringName] = []
var rack: BasketRack
var chute: FryChute
var slot1: OilSlot
var slot2: OilSlot
var bin: Bin


func test_rack_chute_two_slots_lift() -> void:
	_spawn()
	# No frames run in this test, so only the explicit _process calls move the cook clocks.
	rack.interact(player)
	var first: Basket = player.held
	check(first != null and first.state == Basket.State.EMPTY, "the rack hands out an EMPTY basket")
	check_eq(slot1.prompt_text(player), "Fill the basket first", "EMPTY basket prompt")
	slot1.interact(player)
	check(player.held == first and slot1.basket == null, "lowering an EMPTY basket is refused")

	_fill(0.8)
	check_eq(first.portion(), Basket.Portion.FULL, "0.8 fill is a full portion")
	slot1.interact(player)
	check(player.held == null and slot1.basket == first, "the filled basket goes into slot 1")
	check_eq(first.state, Basket.State.COOKING, "lowered basket cooks")
	check_eq(slot1.status_text(), "%d s" % config.cook_time, "slot shows the seconds left")
	check_eq(slot1.prompt_text(player), "Cooking: %d s" % config.cook_time, "cooking prompt")
	slot1.interact(player)
	check(player.held == null and slot1.basket == first, "lifting while COOKING is refused")

	rack.interact(player)
	var second: Basket = player.held
	_fill(0.8)
	check_eq(slot1.prompt_text(player), "Slot occupied", "occupied slot prompt")
	slot1.interact(player)
	check(
		player.held == second and slot1.basket == first, "lowering into an occupied slot is refused"
	)
	check_eq(second.state, Basket.State.FILLED, "the refused basket stays FILLED")
	slot2.interact(player)
	check(slot2.basket == second, "the second basket goes into slot 2")

	slot1._process(config.cook_time)
	slot2._process(config.cook_time)
	check_eq(first.state, Basket.State.READY, "slot 1 ready at cook_time")
	check_eq(second.state, Basket.State.READY, "slot 2 ready at cook_time")
	check_eq(slot1.status_text(), "READY", "slot shows READY")
	slot1.interact(player)
	check(player.held == first and slot1.basket == null, "a READY basket lifts into the hand")
	check_eq(first.state, Basket.State.LIFTED, "lifted basket")
	check(not first.overdone, "lifted on time")
	check_eq(slot2.prompt_text(player), "Hands full", "full hands at a ready slot")

	slot2._process(config.grace_window + config.overcook_limit)
	check_eq(second.state, Basket.State.BURNT, "slot 2 burns")
	check_eq(slot2.status_text(), "BURNT", "slot shows BURNT")
	check_eq(
		events,
		(
			[
				&"basket_taken",
				&"fill_stopped",
				&"basket_lowered",
				&"basket_taken",
				&"fill_stopped",
				&"basket_lowered",
				&"basket_lifted",
			]
			as Array[StringName]
		),
		"station events"
	)
	main.free()


func test_bin_and_q_waste_the_held_basket() -> void:
	_spawn()
	slot1.basket = Basket.new(config)
	slot1.basket.add_fill(0.8)
	slot1.basket.lower()
	slot1._process(config.cook_time + config.grace_window + config.overcook_limit)
	var burnt := slot1.basket
	slot1.interact(player)
	check(player.held == burnt and burnt.state == Basket.State.BURNT, "a BURNT basket lifts")
	bin.interact(player)
	check(player.held == null, "the bin empties the hand")
	check_eq(burnt.state, Basket.State.WASTED, "the bin wastes the basket")
	check_eq(events, [&"basket_lifted", &"item_binned"] as Array[StringName], "bin events")

	rack.interact(player)
	var spare: Basket = player.held
	var drop := InputEventAction.new()
	drop.action = &"drop"
	drop.pressed = true
	Input.parse_input_event(drop)
	await tree.process_frame
	check(player.held == null, "Q empties the hand")
	check_eq(spare.state, Basket.State.WASTED, "Q wastes the basket")
	drop.pressed = false
	Input.parse_input_event(drop)
	main.free()


func test_fill_bar_shows_while_filling() -> void:
	_spawn()
	var bar: Control = main.get_node("HUD/FillBar")
	var zone: Control = main.get_node("HUD/FillBar/Zone")
	# Anchors are 32-bit floats, so compare approximately.
	check(is_equal_approx(zone.anchor_left, config.fill_min), "zone starts at fill_min")
	check(is_equal_approx(zone.anchor_right, config.fill_max), "zone ends at fill_max")
	rack.interact(player)
	chute.interact_hold(player, 1.0)
	await tree.process_frame
	await tree.process_frame
	check(bar.visible, "the fill bar shows while filling")
	var level: Control = main.get_node("HUD/FillBar/Level")
	check(is_equal_approx(level.anchor_right, player.held.fill), "bar level follows the fill")
	chute.interact_release(player)
	await tree.process_frame
	await tree.process_frame
	check(not bar.visible, "the fill bar hides on release")
	main.free()


func test_fry_color() -> void:
	var cfg := GameConfig.new()
	var burn := cfg.cook_time + cfg.grace_window + cfg.overcook_limit
	check_eq(BasketView.fry_color(0.0, cfg), BasketView.PALE, "pale at the start")
	check(BasketView.fry_color(cfg.cook_time, cfg).is_equal_approx(BasketView.GOLDEN), "golden")
	check(BasketView.fry_color(burn, cfg).is_equal_approx(BasketView.DARK), "dark at burn")
	check(BasketView.fry_color(burn * 2, cfg).is_equal_approx(BasketView.DARK), "dark after")


func _spawn() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	player = main.get_node("Player")
	config = main.config
	rack = main.get_node("Kitchen/BasketRack")
	chute = main.get_node("Kitchen/FryChute")
	slot1 = main.get_node("Kitchen/OilSlot1")
	slot2 = main.get_node("Kitchen/OilSlot2")
	bin = main.get_node("Kitchen/Bin")
	for station: Interactable in [rack, chute, slot1, slot2, bin]:
		station.event.connect(
			func(name: StringName, _data: Dictionary) -> void: events.append(name)
		)


## Hold E at the chute until the held basket reaches `amount`, then release.
func _fill(amount: float) -> void:
	chute.interact_hold(player, amount / config.fill_rate)
	chute.interact_release(player)
