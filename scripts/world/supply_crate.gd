## The crew's supply crate. E fills the salt bag to `salt_bag_charges`.
extends Interactable

## The Night system.
var night: Node


func can_use(player: Node) -> bool:
	return player.salt_charges < night.config.salt_bag_charges


func use(player: Node) -> void:
	player.salt_charges = night.config.salt_bag_charges
	night.refilled(self)


func prompt_text(player: Node) -> String:
	if not can_use(player):
		return "Salt bag full"
	return "E: refill salt (%d/%d)" % [player.salt_charges, night.config.salt_bag_charges]
