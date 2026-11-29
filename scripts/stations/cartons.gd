## Scoops the batch on the tray into a carton, which the player then holds.
class_name Cartons
extends Interactable

@export var tray: Tray


func prompt_text(player: Node) -> String:
	if player.held:
		return "Hands full"
	return "E: scoop the fries into a carton" if tray.batch else "Tray is empty"


func interact(player: Node) -> void:
	var batch := tray.batch
	if not player.held and batch and batch.scoop():
		tray.batch = null
		player.held = batch
		event.emit(&"fries_scooped", {"basket": batch})
