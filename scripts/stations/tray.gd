## Holds one batch of drained fries, tipped out of the basket, until it is
## scooped into a carton.
class_name Tray
extends Interactable

## The batch on the tray, or null.
var batch: Basket

var _view := BasketView.new()


func _ready() -> void:
	super()
	_view.config = owner.config
	_view.position.y = size.y
	add_child(_view)


func _process(_delta: float) -> void:
	_view.basket = batch


func prompt_text(player: Node) -> String:
	var held: Basket = player.held
	if held:
		if held.state == Basket.State.LIFTED:
			return "Drain the basket first"
		if held.state != Basket.State.DRAINED:
			return "Only a drained basket tips here"
		return "Tray is full" if batch else "E: tip the fries onto the tray"
	if not batch:
		return "Tray is empty"
	if batch.salted:
		return "Scoop the fries into a carton"
	return "Salt the fries, then scoop them into a carton"


func interact(player: Node) -> void:
	var held: Basket = player.held
	if held and not batch and held.tip():
		batch = held
		player.held = null
		event.emit(&"basket_tipped", {"basket": batch})
