## The node around the shift's OrderBook. Ticks it from _process and spawns the
## two real orders: order 1 after `first_order_delay`, order 2 once the first
## lowered basket has cooked for `second_order_cook_fraction` of `cook_time`, or
## when order 1 resolves, whichever comes first. The shift is over when both
## are resolved. Fake orders never count towards any of that.
class_name OrderManager
extends Node

const REAL_ORDERS := 2

var book: OrderBook
## True once both real orders are resolved.
var shift_over := false

var _config: GameConfig
var _delay_left: float
var _real_spawned := 0
## The first basket lowered into any oil slot this shift, or null.
var _first_lowered: Basket


func _ready() -> void:
	_config = owner.config
	_delay_left = _config.first_order_delay
	book = OrderBook.new(_config)
	book.order_resolved.connect(_on_order_resolved)
	for slot in owner.find_children("*", "OilSlot"):
		slot.event.connect(_on_slot_event)


## The book ticks before anything spawns, so a new order starts with its full clock.
func _process(delta: float) -> void:
	book.tick(delta)
	_delay_left -= delta
	if _real_spawned == 0 and _delay_left <= 0.0:
		_spawn()
	var cook_point := _config.second_order_cook_fraction * _config.cook_time
	if _real_spawned == 1 and _first_lowered and _first_lowered.cook_clock >= cook_point:
		_spawn()


## Delivers a carton to the oldest open real order. Returns that order, or null.
func hand_off(basket: Basket) -> OrderBook.Order:
	return book.hand_off(basket)


func has_open_order() -> bool:
	return book.orders.any(
		func(order: OrderBook.Order) -> bool:
			return not order.is_fake and order.result == OrderBook.Result.PENDING
	)


## The horror hook. Nothing in v0.1 calls it.
func inject_fake_order() -> OrderBook.Order:
	return book.add_order(true)


func _spawn() -> void:
	_real_spawned += 1
	book.add_order()


func _on_order_resolved(order: OrderBook.Order) -> void:
	if order.is_fake:
		return
	if _real_spawned == 1:
		_spawn()
	shift_over = _real_spawned == REAL_ORDERS and not has_open_order()


func _on_slot_event(event_name: StringName, data: Dictionary) -> void:
	if event_name == &"basket_lowered" and not _first_lowered:
		_first_lowered = data["basket"]
