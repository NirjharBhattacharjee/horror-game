extends TestCase

# No test awaits a frame, so only the explicit _process calls move any clock.

var main: Node
var player: Node
var config: GameConfig
var orders: OrderManager
var hud: CanvasLayer
var slot1: OilSlot
var counter: Counter


func test_perfect_order_one() -> void:
	_spawn()
	var rack: BasketRack = main.get_node("Kitchen/BasketRack")
	var chute: FryChute = main.get_node("Kitchen/FryChute")
	var rail: DrainRail = main.get_node("Kitchen/DrainRail")
	var tray: Tray = main.get_node("Kitchen/Tray")
	var salt: SaltShaker = main.get_node("Kitchen/SaltShaker")
	var cartons: Cartons = main.get_node("Kitchen/Cartons")

	orders._process(config.first_order_delay - 0.5)
	hud._process(0.0)
	check_eq(_tickets().size(), 0, "no ticket before first_order_delay")
	orders._process(0.5)
	hud._process(0.0)
	check_eq(_tickets().size(), 1, "order 1 shows a ticket")
	check_eq(
		_tickets()[0].label.text, "Order 1   %d s" % config.order_time_limit, "ticket countdown"
	)

	rack.interact(player)
	chute.interact_hold(player, 0.8 / config.fill_rate)
	chute.interact_release(player)
	slot1.interact(player)
	slot1._process(config.cook_time)
	slot1.interact(player)
	rail.interact(player)
	rail._process(config.drain_time)
	rail.interact(player)
	tray.interact(player)
	salt.interact(player)
	cartons.interact(player)
	counter.interact(player)

	check(player.held == null, "the counter takes the carton")
	check_eq(orders.book.counts()[&"perfect"], 1, "order 1 is perfect")
	hud._process(0.0)
	var first: Control = _tickets()[0]
	check_eq(first.color, hud.TICKET_COLORS[OrderBook.Result.PERFECT], "perfect ticket is green")
	check_eq(first.label.text, "Order 1: PERFECT", "perfect ticket text")
	check_eq(hud.counts.text, "Perfect 1   Okay 0   Fail 0", "counts")
	check_eq(_tickets().size(), 2, "resolving order 1 spawns order 2")
	hud._process(hud.ticket_linger)
	check(_tickets().size() == 1 and _tickets()[0].order.id == 2, "the resolved ticket goes")
	check(not orders.shift_over and not hud.summary.visible, "the shift is not over")
	main.free()


func test_order_two_at_the_cook_point() -> void:
	_spawn()
	orders._process(config.first_order_delay)
	var basket := Basket.new(config)
	basket.add_fill(0.8)
	player.held = basket
	slot1.interact(player)
	var point := config.second_order_cook_fraction * config.cook_time
	slot1._process(point / 2)
	orders._process(0.0)
	check_eq(orders.book.orders.size(), 1, "no order 2 before the cook point")
	slot1._process(point / 2)
	orders._process(0.0)
	check_eq(orders.book.orders.size(), 2, "order 2 at the cook point")
	check_eq(orders.book.orders[1].time_left, config.order_time_limit, "order 2 full clock")
	main.free()


func test_basket_past_cook_point_before_order_one() -> void:
	_spawn()
	var basket := Basket.new(config)
	basket.add_fill(0.8)
	player.held = basket
	slot1.interact(player)
	slot1._process(config.second_order_cook_fraction * config.cook_time)
	orders._process(config.first_order_delay)
	check_eq(orders.book.orders.size(), 2, "order 2 spawns with order 1")
	main.free()


func test_unsalted_order_is_okay() -> void:
	_spawn()
	player.held = _bagged()
	check_eq(counter.prompt_text(player), "No open order", "no-order prompt")
	counter.interact(player)
	check(player.held != null, "the counter refuses with no open order")
	check_eq(player.held.state, Basket.State.BAGGED, "the refused carton stays BAGGED")

	orders._process(config.first_order_delay)
	counter.interact(player)
	check_eq(orders.book.counts()[&"okay"], 1, "unsalted scores okay")
	hud._process(0.0)
	var ticket: Control = _tickets()[0]
	check_eq(ticket.color, hud.TICKET_COLORS[OrderBook.Result.OKAY], "okay ticket is yellow")
	check_eq(ticket.label.text, "Order 1: OKAY (unsalted)", "okay ticket lists the flaw")
	main.free()


func test_idle_shift_ends_with_two_fails() -> void:
	_spawn()
	orders._process(config.first_order_delay)
	orders._process(config.order_time_limit)
	check_eq(orders.book.orders.size(), 2, "order 1 timing out spawns order 2")
	check_eq(orders.book.orders[1].time_left, config.order_time_limit, "order 2 full clock")
	check(not orders.shift_over, "one order still open")
	orders._process(config.order_time_limit)
	check(orders.shift_over, "both orders resolved")
	check_eq(orders.book.counts()[&"fail"], 2, "two fails")
	hud._process(0.0)
	check(hud.summary.visible, "the summary shows")
	check_eq(
		hud.summary_text.text,
		"Shift over\n\nPerfect 0   Okay 0   Fail 2\n\nR: restart",
		"summary text"
	)
	for ticket: Control in _tickets():
		check_eq(ticket.color, hud.TICKET_COLORS[OrderBook.Result.FAIL], "failed ticket is red")
	main.free()


func test_fake_order_shows_a_ticket_and_counts_nothing() -> void:
	_spawn()
	var zero := {&"perfect": 0, &"okay": 0, &"fail": 0}
	orders.inject_fake_order()
	hud._process(0.0)
	check_eq(_tickets().size(), 1, "a fake order shows a ticket")
	player.held = _bagged()
	counter.interact(player)
	check(player.held != null, "a fake order takes no carton")
	player.waste_held()

	orders._process(config.first_order_delay)
	orders._process(config.order_time_limit - config.first_order_delay)
	check_eq(orders.book.orders[0].result, OrderBook.Result.FAIL, "the fake times out")
	check_eq(orders.book.counts(), zero, "a fake fail is not counted")
	check_eq(orders.book.orders.size(), 2, "a fake resolving does not spawn order 2")

	orders._process(config.first_order_delay)
	orders._process(config.order_time_limit / 2)
	orders.inject_fake_order()
	orders._process(config.order_time_limit / 2)
	check(not orders.has_open_order(), "no real order open")
	check(orders.shift_over, "an open fake order does not hold the shift")
	check_eq(orders.book.counts()[&"fail"], 2, "only the real orders count")
	main.free()


func _spawn() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	player = main.get_node("Player")
	config = main.config
	orders = main.get_node("OrderManager")
	hud = main.get_node("HUD")
	slot1 = main.get_node("Kitchen/OilSlot1")
	counter = main.get_node("Kitchen/Counter")


func _tickets() -> Array[Node]:
	return hud.tickets.get_children()


## A carton of on-time, full-portion fries, unsalted.
func _bagged() -> Basket:
	var basket := Basket.new(config)
	basket.add_fill(0.8)
	basket.lower()
	basket.tick(config.cook_time)
	basket.lift()
	basket.hang()
	basket.tick(config.drain_time)
	basket.tip()
	basket.scoop()
	return basket
