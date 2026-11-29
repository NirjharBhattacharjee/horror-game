## One fryer slot. Takes a filled basket, ticks it from _process (nothing else
## moves the cook clock), shows the seconds left, then READY, then BURNT, and
## gives the basket back on E once it is ready or burnt. Hot oil burns: an
## empty hand in a free slot, a basket pushed into an occupied slot (wasted),
## and an overfilled basket lowered (it still cooks).
class_name OilSlot
extends Interactable

## The basket in the oil, or null.
var basket: Basket

var _config: GameConfig
var _view := BasketView.new()
var _sign := Label3D.new()


func _ready() -> void:
	super()
	_config = owner.config
	_view.config = _config
	_view.position.y = size.y
	add_child(_view)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.position.y = size.y + 0.4
	add_child(_sign)


func _process(delta: float) -> void:
	if basket:
		basket.tick(delta)
	_view.basket = basket
	_sign.text = status_text()


## The seconds left while cooking, then READY, then BURNT. Empty when free.
func status_text() -> String:
	if not basket:
		return ""
	match basket.state:
		Basket.State.COOKING:
			return "%d s" % ceili(_config.cook_time - basket.cook_clock)
		Basket.State.READY:
			return "READY"
	return "BURNT"


func prompt_text(player: Node) -> String:
	var held: Basket = player.held
	if basket:
		if held:
			return "Slot occupied" if held.state == Basket.State.FILLED else "Hands full"
		var cooking := basket.state == Basket.State.COOKING
		return "Cooking: %s" % status_text() if cooking else "E: lift the basket"
	if not held:
		return "Hot oil!"
	match held.state:
		Basket.State.FILLED:
			var over := held.portion() == Basket.Portion.OVER
			return "E: lower the basket" + (" (overfilled: it will splash!)" if over else "")
		Basket.State.EMPTY:
			return "Fill the basket first"
	return "Only a filled basket goes in"


func interact(player: Node) -> void:
	var held: Basket = player.held
	if basket and not held and basket.lift():
		player.held = basket
		basket = null
		event.emit(&"basket_lifted", {"basket": player.held})
	elif basket and held and held.state == Basket.State.FILLED:
		player.burn(&"splash_occupied")
	elif not basket and not held:
		player.burn(&"hot_oil")
	elif not basket and held and held.lower():
		basket = held
		player.held = null
		event.emit(&"basket_lowered", {"basket": basket})
		if basket.portion() == Basket.Portion.OVER:
			player.burn(&"splash_over")
