## Fills the held basket at `fill_rate` while E is held.
class_name FryChute
extends Interactable

## The basket being filled while E is held, or null. The HUD shows its fill bar.
var filling: Basket


func prompt_text(player: Node) -> String:
	var held: Basket = player.held
	if not held:
		return "Take a basket first"
	if held.state not in [Basket.State.EMPTY, Basket.State.FILLED]:
		return "Only an empty basket can be filled"
	return "Hold E: fill the basket (%d%%)" % roundi(held.fill * 100)


func interact(_player: Node) -> void:
	pass


func interact_hold(player: Node, delta: float) -> void:
	var held: Basket = player.held
	filling = held if held and held.add_fill(owner.config.fill_rate * delta) else null


func interact_release(_player: Node) -> void:
	if filling:
		event.emit(&"fill_stopped", {"basket": filling})
		filling = null
