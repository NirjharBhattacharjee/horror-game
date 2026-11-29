## Hands a carton off to the oldest open order, through the OrderManager. With
## no open order it refuses. The last carton handed off stays on show.
class_name Counter
extends Interactable

@export var orders: OrderManager

## The last carton handed off, or null.
var carton: Basket

var _view := BasketView.new()


func _ready() -> void:
	super()
	_view.config = owner.config
	_view.position.y = size.y
	add_child(_view)


func _process(_delta: float) -> void:
	_view.basket = carton


func prompt_text(player: Node) -> String:
	var held: Basket = player.held
	if not held or held.state != Basket.State.BAGGED:
		return "Bring a carton"
	return "E: hand off the carton" if orders.has_open_order() else "No open order"


func interact(player: Node) -> void:
	var held: Basket = player.held
	if held and orders.hand_off(held):
		carton = held
		player.held = null
		event.emit(&"handed_off", {"basket": held})
