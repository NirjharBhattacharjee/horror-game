extends TestCase

var main: Node
var player: Node
var config: GameConfig
var events: Array[StringName] = []
var rail: DrainRail
var tray: Tray
var salt: SaltShaker
var cartons: Cartons
var counter: Counter


func test_lifted_basket_to_delivered() -> void:
	_spawn()
	# No frames run in this test, so only the explicit _process calls move the drain clocks.
	var first := _lifted()
	player.held = first
	check_eq(tray.prompt_text(player), "Drain the basket first", "undrained tip prompt")
	tray.interact(player)
	check(player.held == first and tray.batch == null, "tipping an undrained basket is refused")
	check_eq(rail.prompt_text(player), "E: hang the basket", "hang prompt")
	rail.interact(player)
	check(player.held == null and rail.hooks[0] == first, "the basket hangs on hook 1")
	check_eq(first.state, Basket.State.DRAINING, "hung basket drains")
	check_eq(
		rail.prompt_text(player), "Draining: %d s" % ceili(config.drain_time), "draining prompt"
	)
	rail.interact(player)
	check(player.held == null and rail.hooks[0] == first, "taking a draining basket is refused")

	var second := _lifted()
	player.held = second
	rail.interact(player)
	check(rail.hooks[1] == second, "the rail holds a second basket")
	player.held = _lifted()
	check_eq(rail.prompt_text(player), "Rail is full", "full rail prompt")
	rail.interact(player)
	check(player.held != null, "hanging on a full rail is refused")
	player.waste_held()

	rail._process(config.drain_time)
	check_eq(first.state, Basket.State.DRAINED, "hook 1 drained")
	check_eq(second.state, Basket.State.DRAINED, "hook 2 drained")
	check_eq(salt.prompt_text(player), "Tray is empty", "salt on empty tray prompt")
	check_eq(cartons.prompt_text(player), "Tray is empty", "scoop from empty tray prompt")
	salt.interact(player)
	cartons.interact(player)
	check(player.held == null, "scooping an empty tray is refused")
	check_eq(rail.prompt_text(player), "E: take the drained basket", "take prompt")
	rail.interact(player)
	check(player.held == first and rail.hooks[0] == null, "the drained basket comes off")
	tray.interact(player)
	check(player.held == null and tray.batch == first, "the basket tips onto the tray")
	check_eq(first.state, Basket.State.IN_TRAY, "tipped")

	rail.interact(player)
	check(player.held == second, "the second drained basket comes off")
	check_eq(tray.prompt_text(player), "Tray is full", "full tray prompt")
	tray.interact(player)
	check(player.held == second and tray.batch == first, "tipping onto a full tray is refused")
	player.waste_held()

	salt.interact(player)
	check(first.salted, "the batch is salted")
	check_eq(salt.prompt_text(player), "Already salted", "salted prompt")
	tray._process(0.0)
	var tray_view: BasketView = tray._view
	tray_view._process(0.0)
	check(tray_view._fries.visible and not tray_view._frame.visible, "fries show on the tray")
	check(tray_view._salt.visible, "the salt shows on the tray")

	cartons.interact(player)
	check(player.held == first and tray.batch == null, "the batch is scooped into a carton")
	check_eq(first.state, Basket.State.BAGGED, "bagged")
	main.get_node("OrderManager")._process(config.first_order_delay)
	check_eq(counter.prompt_text(player), "E: hand off the carton", "hand-off prompt")
	counter.interact(player)
	check(player.held == null and counter.carton == first, "the carton goes on the counter")
	check_eq(first.state, Basket.State.DELIVERED, "delivered")
	counter._process(0.0)
	var counter_view: BasketView = counter._view
	counter_view._process(0.0)
	check(counter_view.visible and counter_view._carton.visible, "the carton shows on the counter")

	check_eq(
		events,
		(
			[
				&"basket_hung",
				&"basket_hung",
				&"basket_tipped",
				&"fries_salted",
				&"fries_scooped",
				&"handed_off",
			]
			as Array[StringName]
		),
		"station events"
	)
	main.free()


func _spawn() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	player = main.get_node("Player")
	config = main.config
	rail = main.get_node("Kitchen/DrainRail")
	tray = main.get_node("Kitchen/Tray")
	salt = main.get_node("Kitchen/SaltShaker")
	cartons = main.get_node("Kitchen/Cartons")
	counter = main.get_node("Kitchen/Counter")
	for station: Interactable in [rail, tray, salt, cartons, counter]:
		station.event.connect(
			func(name: StringName, _data: Dictionary) -> void: events.append(name)
		)


## A basket cooked on time and lifted, as the oil slot hands it over.
func _lifted() -> Basket:
	var basket := Basket.new(config)
	basket.add_fill(0.8)
	basket.lower()
	basket.tick(config.cook_time)
	basket.lift()
	return basket
