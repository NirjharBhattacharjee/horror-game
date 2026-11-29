## Salts the batch on the tray, whatever the player holds.
class_name SaltShaker
extends Interactable

@export var tray: Tray


func prompt_text(_player: Node) -> String:
	if not tray.batch:
		return "Tray is empty"
	return "Already salted" if tray.batch.salted else "E: salt the fries"


func interact(_player: Node) -> void:
	if tray.batch and not tray.batch.salted and tray.batch.salt():
		event.emit(&"fries_salted", {"basket": tray.batch})
