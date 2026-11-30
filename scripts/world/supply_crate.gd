## The crew's supply crate. E fills the salt bag to `salt_bag_charges` and, on
## night 3, hands out the candles (`Night.candle_stock`).
extends Interactable

## The Night system.
var night: Node


func can_use(player: Node) -> bool:
	return (
		player.salt_charges < night.config.salt_bag_charges or player.candles < night.candle_stock()
	)


func use(player: Node) -> void:
	player.salt_charges = night.config.salt_bag_charges
	player.candles = maxi(player.candles, night.candle_stock())
	night.refilled(self)


func prompt_text(player: Node) -> String:
	if not can_use(player):
		return "Salt bag full"
	var text := "E: refill salt (%d/%d)" % [player.salt_charges, night.config.salt_bag_charges]
	return text + " and take candles" if player.candles < night.candle_stock() else text
