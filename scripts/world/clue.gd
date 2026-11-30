## Some of the priest's notes. Hold E for `clue_read_time` to read them, from
## night 2 on. The Night system spawned it, set `night` and `index`, and keeps
## which clues are read.
extends Interactable

## The Night system.
var night: Node
## Which syllable of the name this clue holds: 0, 1 or 2.
var index := 0


func hold_time() -> float:
	return night.config.clue_read_time


func can_use(_player: Node) -> bool:
	return night.can_read(index)


func use(_player: Node) -> void:
	night.read_clue(index)


func prompt_text(_player: Node) -> String:
	if night.known[index] != "":
		return "Read: %s" % night.known[index].to_upper()
	return "Hold E: read the notes" if night.can_read(index) else "Old papers"
