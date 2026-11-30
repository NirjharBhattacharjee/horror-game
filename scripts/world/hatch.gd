## The iron hatch in the fireplace, on night 3. Hold E for `seal_time` to open
## it once the candles are lit. The Night system set `night` and `door` (the
## house's hatch, hidden while open).
extends Interactable

## The Night system.
var night: Node
var door: Node3D
var open := false


func set_open(on: bool) -> void:
	open = on
	if door:
		door.visible = not on


func hold_time() -> float:
	return night.config.seal_time


func can_use(_player: Node) -> bool:
	return not open and night.unlocked("hatch")


func use(_player: Node) -> void:
	night.open_hatch(self)


func prompt_text(_player: Node) -> String:
	if open:
		return "Open"
	return "Hold E: open the hatch" if night.unlocked("hatch") else "A small iron hatch"
