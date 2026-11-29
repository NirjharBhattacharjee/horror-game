## Takes a carton and delivers it. Until T7 it delivers any carton; the last
## one handed off stays on show.
class_name Counter
extends Interactable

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
	if held and held.state == Basket.State.BAGGED:
		return "E: hand off the carton"
	return "Bring a carton"


func interact(player: Node) -> void:
	var held: Basket = player.held
	if held and held.deliver():
		carton = held
		player.held = null
		event.emit(&"handed_off", {"basket": held})
