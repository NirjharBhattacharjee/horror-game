## Hands out empty baskets and takes back unused ones. It never runs out.
class_name BasketRack
extends Interactable


func prompt_text(player: Node) -> String:
	var held: Basket = player.held
	if not held:
		return "E: take a basket"
	if held.state == Basket.State.EMPTY:
		return "E: put the basket back"
	return "Hands full"


func interact(player: Node) -> void:
	var held: Basket = player.held
	if not held:
		player.held = Basket.new(owner.config)
		event.emit(&"basket_taken", {"basket": player.held})
	elif held.state == Basket.State.EMPTY:
		player.held = null
