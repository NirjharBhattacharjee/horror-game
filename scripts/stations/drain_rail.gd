## Two hooks. Takes a lifted basket, ticks the hanging baskets from _process
## (nothing else moves the drain clock), and gives a basket back once drained.
class_name DrainRail
extends Interactable

const HOOK_SPACING := 0.35

## One entry per hook: the basket hanging there, or null.
var hooks: Array[Basket] = [null, null]

var _views: Array[BasketView] = []


func _ready() -> void:
	super()
	for i in hooks.size():
		var view := BasketView.new()
		view.config = owner.config
		view.position = Vector3((i - (hooks.size() - 1) / 2.0) * HOOK_SPACING, size.y, 0)
		add_child(view)
		_views.append(view)


func _process(delta: float) -> void:
	for i in hooks.size():
		if hooks[i]:
			hooks[i].tick(delta)
		_views[i].basket = hooks[i]


func prompt_text(player: Node) -> String:
	var held: Basket = player.held
	if held:
		if held.state == Basket.State.LIFTED:
			return "E: hang the basket" if hooks.has(null) else "Rail is full"
		return "Hands full" if _drained() else "Only a lifted basket hangs here"
	if _drained():
		return "E: take the drained basket"
	var left := INF
	for basket in hooks:
		if basket:
			left = minf(left, owner.config.drain_time - basket.drain_clock)
	return "Draining: %d s" % ceili(left) if left < INF else "Nothing on the rail"


func interact(player: Node) -> void:
	var held: Basket = player.held
	if held:
		var hook := hooks.find(null)
		if hook != -1 and held.hang():
			hooks[hook] = held
			player.held = null
			event.emit(&"basket_hung", {"basket": held})
		return
	var drained := _drained()
	if drained:
		hooks[hooks.find(drained)] = null
		player.held = drained


## The first drained basket on the rail, or null.
func _drained() -> Basket:
	for basket in hooks:
		if basket and basket.state == Basket.State.DRAINED:
			return basket
	return null
