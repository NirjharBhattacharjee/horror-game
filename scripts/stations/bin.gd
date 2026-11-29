## Wastes whatever the player holds.
class_name Bin
extends Interactable


func prompt_text(player: Node) -> String:
	return "E: bin it" if player.held else "Nothing to bin"


func interact(player: Node) -> void:
	var held: Basket = player.held
	if held:
		player.waste_held()
		event.emit(&"item_binned", {"basket": held})
