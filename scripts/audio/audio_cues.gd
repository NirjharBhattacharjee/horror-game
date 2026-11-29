## Every sound in the game, one bus per cue. Listens only to signals: the oil
## slots' `event`, the order book's `order_added` and `order_resolved`, and the
## player's `burned`. No other script plays a sound, so a later scare script
## can swap or distort one bus without touching a station.
class_name AudioCues
extends Node

## Seconds from one cook beep to the next. Presentation only.
const BEEP_REPEAT := 0.6
## Seconds one cook beep sounds. Presentation only.
const BEEP_LEN := 0.15
## Sizzle loudness (linear) at zero cook progress; full progress is 1.0.
const SIZZLE_QUIET := 0.25
## Cook beep pitch of the first slot. Each next slot is a semitone up, so two clash.
const BEEP_HZ := 880.0

var order_beep := _player(&"OrderBeep", Tone.make(660.0, 0.15) + Tone.make(990.0, 0.2))
var result := _player(&"Result")
var burn := _player(&"Burn", Tone.make(0.0, 0.5, 0.4, 1.0) + Tone.make(120.0, 0.25, 0.7, 0.2))
## Per oil slot: its looping cook beep and its looping sizzle.
var cook_beeps := {}
var sizzles := {}
var result_streams := {
	OrderBook.Result.PERFECT: Tone.stream(Tone.make(1046.0, 0.15) + Tone.make(1568.0, 0.4)),
	OrderBook.Result.OKAY: Tone.stream(Tone.make(523.0, 0.4, 0.4, 0.0, false)),
	OrderBook.Result.FAIL: Tone.stream(Tone.make(98.0, 0.7, 0.6, 0.3, false)),
}

## The basket in each slot's oil, from the slot's own events.
var _in_oil := {}


func _ready() -> void:
	for node in [order_beep, result, burn]:
		add_child(node)
	var pitch := BEEP_HZ
	for slot: OilSlot in owner.find_children("*", "OilSlot"):
		cook_beeps[slot] = _player(
			&"CookBeep",
			Tone.make(pitch, BEEP_LEN, 0.4, 0.0, true, maxf(BEEP_REPEAT - BEEP_LEN, 0.0)),
			true
		)
		sizzles[slot] = _player(&"Sizzle", Tone.make(0.0, 1.0, 0.3, 1.0, false), true)
		add_child(cook_beeps[slot])
		add_child(sizzles[slot])
		slot.event.connect(_on_slot_event.bind(slot))
		pitch *= pow(2.0, 1.0 / 12.0)
	var book: OrderBook = owner.get_node("OrderManager").book
	book.order_added.connect(_on_order_added)
	book.order_resolved.connect(_on_order_resolved)
	owner.get_node("Player").burned.connect(func(_cause: StringName) -> void: burn.play())


func _process(_delta: float) -> void:
	for slot: OilSlot in _in_oil:
		var progress: float = _in_oil[slot].cook_progress()
		sizzles[slot].volume_db = linear_to_db(lerpf(SIZZLE_QUIET, 1.0, progress))


func _on_slot_event(event_name: StringName, data: Dictionary, slot: OilSlot) -> void:
	var basket: Basket = data.get("basket")
	if event_name == &"basket_lowered":
		_in_oil[slot] = basket
		# The next change is COOKING to READY (or straight to BURNT), so once is enough.
		basket.state_changed.connect(_on_basket_changed.bind(slot), CONNECT_ONE_SHOT)
		sizzles[slot].volume_db = linear_to_db(SIZZLE_QUIET)
		sizzles[slot].play()
	elif event_name == &"basket_lifted":
		_in_oil.erase(slot)
		cook_beeps[slot].stop()
		sizzles[slot].stop()


func _on_basket_changed(_from: Basket.State, to: Basket.State, slot: OilSlot) -> void:
	if to in [Basket.State.READY, Basket.State.BURNT]:
		cook_beeps[slot].play()


func _on_order_added(order: OrderBook.Order) -> void:
	if not order.is_fake:
		order_beep.play()


func _on_order_resolved(order: OrderBook.Order) -> void:
	if order.is_fake:
		return
	result.stream = result_streams[order.result]
	result.play()


static func _player(
	bus: StringName, samples := PackedFloat32Array(), loop := false
) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.bus = bus
	if not samples.is_empty():
		node.stream = Tone.stream(samples, loop)
	return node
