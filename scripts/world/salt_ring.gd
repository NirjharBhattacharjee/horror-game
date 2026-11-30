## The salt ring in front of the fireplace, on night 3: a salt line that costs
## one charge and calls `pour_ring`. The Night system set `night`.
extends "res://scripts/world/salt_line.gd"


func can_use(player: Node) -> bool:
	return super(player) and night.unlocked("ring")


func use(player: Node) -> void:
	player.salt_charges -= 1
	night.pour_ring(self)


func prompt_text(player: Node) -> String:
	if not laid and not night.unlocked("ring"):
		return "Scuffed floorboards"
	return "Poured" if laid else super(player).replace("lay salt", "pour the ring")
