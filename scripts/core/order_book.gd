## The open and finished orders of one shift, and their scores. Time moves only
## when the holder calls tick(delta). A carton handed off goes to the oldest
## pending real order. Fake orders are a horror hook: never matched, never counted.
class_name OrderBook
extends RefCounted

## Fires once per order, when it is added.
signal order_added(order: Order)
## Fires once per order, when it leaves PENDING.
signal order_resolved(order: Order)

enum Result { PENDING, PERFECT, OKAY, FAIL }


class Order:
	extends RefCounted
	var id: int
	var time_left: float
	var result := Result.PENDING
	var flaws: Array[StringName] = []
	var is_fake: bool

	func _init(order_id: int, time_limit: float, fake: bool) -> void:
		id = order_id
		time_left = time_limit
		is_fake = fake


## Every order added, oldest first. Read it, don't write it.
var orders: Array[Order] = []

var _config: GameConfig
var _next_id := 1


func _init(config: GameConfig) -> void:
	_config = config


func add_order(is_fake := false) -> Order:
	var order := Order.new(_next_id, _config.order_time_limit, is_fake)
	_next_id += 1
	orders.append(order)
	order_added.emit(order)
	return order


## An order whose clock reaches zero fails. Iterates a copy, so an order added
## from an order_resolved handler is not ticked by the same delta.
func tick(delta: float) -> void:
	for order in orders.duplicate():
		if order.result != Result.PENDING:
			continue
		order.time_left = maxf(order.time_left - delta, 0.0)
		if order.time_left <= 0.0:
			_resolve(order, Result.FAIL)


## Delivers a BAGGED basket to the oldest pending real order and scores it:
## PERFECT with no flaws, OKAY with any. Returns null and leaves the basket
## alone when it is not BAGGED or no real order is pending.
func hand_off(basket: Basket) -> Order:
	if basket.state != Basket.State.BAGGED:
		return null
	for order in orders:
		if order.result == Result.PENDING and not order.is_fake:
			basket.deliver()
			order.flaws = basket.flaws()
			_resolve(order, Result.PERFECT if order.flaws.is_empty() else Result.OKAY)
			return order
	return null


## Real orders only.
func counts() -> Dictionary:
	var found := {&"perfect": 0, &"okay": 0, &"fail": 0}
	for order in orders:
		if order.is_fake:
			continue
		match order.result:
			Result.PERFECT:
				found[&"perfect"] += 1
			Result.OKAY:
				found[&"okay"] += 1
			Result.FAIL:
				found[&"fail"] += 1
	return found


func _resolve(order: Order, result: Result) -> void:
	order.result = result
	order_resolved.emit(order)
