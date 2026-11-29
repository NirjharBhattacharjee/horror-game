extends TestCase

const R := OrderBook.Result

var cfg := GameConfig.new()


func test_hand_off_goes_to_oldest_pending_real_order() -> void:
	var book := OrderBook.new(cfg)
	var first := book.add_order()
	var second := book.add_order()
	var basket := _bagged(true, cfg.fill_min)
	check(book.hand_off(basket) == first, "first order gets it")
	check_eq(basket.state, Basket.State.DELIVERED, "basket delivered")
	check_eq(first.result, R.PERFECT, "first perfect")
	check_eq(first.flaws, [] as Array[StringName], "no flaws")
	check_eq(second.result, R.PENDING, "second still pending")
	check(book.hand_off(_bagged(true, cfg.fill_min)) == second, "second order gets the next")


func test_flaws_give_okay() -> void:
	var cases: Array = [
		[false, cfg.fill_min, false, [&"unsalted"]],
		[true, cfg.fill_min / 2.0, false, [&"short_portion"]],
		[true, cfg.fill_min, true, [&"overdone"]],
		[false, cfg.fill_min / 2.0, false, [&"short_portion", &"unsalted"]],
		[false, cfg.fill_min / 2.0, true, [&"short_portion", &"unsalted", &"overdone"]],
	]
	for c: Array in cases:
		var book := OrderBook.new(cfg)
		var order := book.add_order()
		book.hand_off(_bagged(c[0], c[1], c[2]))
		var want: Array[StringName] = []
		want.assign(c[3])
		check_eq(order.result, R.OKAY, "okay for %s" % [want])
		check_eq(order.flaws, want, "flaws recorded")


func test_fails_when_clock_reaches_exactly_zero() -> void:
	var book := OrderBook.new(cfg)
	var resolved: Array = []
	book.order_resolved.connect(func(o: OrderBook.Order) -> void: resolved.append(o))
	var order := book.add_order()
	book.tick(cfg.order_time_limit / 2.0)
	check_eq(order.result, R.PENDING, "pending at half time")
	book.tick(cfg.order_time_limit / 2.0)
	check_eq(order.result, R.FAIL, "fail at zero")
	check_eq(order.time_left, 0.0, "clock at zero")
	book.tick(1.0)
	check_eq(resolved.size(), 1, "resolved once")


func test_order_added_on_resolve_keeps_full_clock() -> void:
	var book := OrderBook.new(cfg)
	var spawned: Array = []
	book.order_resolved.connect(func(_o: OrderBook.Order) -> void: spawned.append(book.add_order()))
	book.add_order()
	book.tick(cfg.order_time_limit)
	check_eq(spawned.size(), 1, "one order spawned on resolve")
	check_eq(spawned[0].time_left, cfg.order_time_limit, "full clock")
	check_eq(spawned[0].result, R.PENDING, "still pending")


func test_hand_off_after_timeout_goes_to_next() -> void:
	var book := OrderBook.new(cfg)
	var first := book.add_order()
	book.tick(cfg.order_time_limit / 2.0)
	var second := book.add_order()
	book.tick(cfg.order_time_limit / 2.0)
	check_eq(first.result, R.FAIL, "first failed")
	check(book.hand_off(_bagged(true, cfg.fill_min)) == second, "second gets it")
	check_eq(second.result, R.PERFECT, "second perfect")


func test_no_pending_order_refuses() -> void:
	var book := OrderBook.new(cfg)
	var basket := _bagged(true, cfg.fill_min)
	check(book.hand_off(basket) == null, "empty book")
	book.add_order()
	book.tick(cfg.order_time_limit)
	check(book.hand_off(basket) == null, "only a failed order")
	check_eq(basket.state, Basket.State.BAGGED, "basket stays bagged")


func test_unbagged_basket_refused() -> void:
	var book := OrderBook.new(cfg)
	var order := book.add_order()
	var basket := Basket.new(cfg)
	check(book.hand_off(basket) == null, "empty basket refused")
	check_eq(order.result, R.PENDING, "order untouched")


func test_fake_order_never_matched_or_counted() -> void:
	var book := OrderBook.new(cfg)
	var fake := book.add_order(true)
	check(fake.is_fake, "is_fake")
	var basket := _bagged(true, cfg.fill_min)
	check(book.hand_off(basket) == null, "fake not matched")
	check_eq(basket.state, Basket.State.BAGGED, "basket stays bagged")
	var real := book.add_order()
	check(book.hand_off(basket) == real, "real order behind the fake gets it")
	check_eq(fake.result, R.PENDING, "fake still pending")
	book.tick(cfg.order_time_limit)
	check_eq(fake.result, R.FAIL, "fake times out")
	check_eq(book.counts(), {&"perfect": 1, &"okay": 0, &"fail": 0}, "fake not counted")


func test_counts_and_signals_once_per_order() -> void:
	var book := OrderBook.new(cfg)
	var added: Array = []
	var resolved: Array = []
	book.order_added.connect(func(o: OrderBook.Order) -> void: added.append(o.id))
	book.order_resolved.connect(func(o: OrderBook.Order) -> void: resolved.append(o.id))
	check_eq(book.counts(), {&"perfect": 0, &"okay": 0, &"fail": 0}, "empty")
	for i in 4:
		book.add_order()
	book.hand_off(_bagged(true, cfg.fill_min))
	book.hand_off(_bagged(false, cfg.fill_min))
	book.tick(cfg.order_time_limit)
	book.tick(cfg.order_time_limit)
	check_eq(book.counts(), {&"perfect": 1, &"okay": 1, &"fail": 2}, "counts")
	check_eq(added, [1, 2, 3, 4], "added once each")
	check_eq(resolved, [1, 2, 3, 4], "resolved once each")


## A basket taken all the way to BAGGED.
func _bagged(salted: bool, fill: float, overdone := false) -> Basket:
	var b := Basket.new(cfg)
	b.add_fill(fill)
	b.lower()
	b.tick(cfg.cook_time + (cfg.grace_window + cfg.overcook_limit / 2.0 if overdone else 0.0))
	b.lift()
	b.hang()
	b.tick(cfg.drain_time)
	b.tip()
	if salted:
		b.salt()
	b.scoop()
	return b
