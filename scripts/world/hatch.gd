## The iron hatch in the fireplace, on night 3. Hold E for `hatch_open_time` to open
## it once the candles are lit. The Night system set `night` and `door` (the
## house's hatch, hidden while open).
extends Interactable

## The Night system.
var night: Node
var door: Node3D
var open := false


## The Occupant's hatch scare draws the door when it is there (it hides the
## house's own); without it, the house's door is hidden while open.
func set_open(on: bool) -> void:
	open = on
	var occupant: Node = night.get_node_or_null(^"../Occupant") if night else null
	var scare: Node = occupant.scares.get("hatch") if occupant else null
	if scare:
		scare.hold_open(on)
	elif door:
		door.visible = not on


func hold_time() -> float:
	return night.config.hatch_open_time


func can_use(_player: Node) -> bool:
	return not open and night.unlocked("hatch")


func use(_player: Node) -> void:
	night.open_hatch(self)


func prompt_text(_player: Node) -> String:
	if open:
		return "Open"
	return "Hold E: open the hatch" if night.unlocked("hatch") else "A small iron hatch"
