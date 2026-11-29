extends TestCase

# Only the explicit _process and tick calls move any clock.

const BUSES: Array[StringName] = [&"OrderBeep", &"CookBeep", &"Sizzle", &"Result", &"Burn"]

var main: Node
var player: Node
var config: GameConfig
var audio: AudioCues
var book: OrderBook
var slot1: OilSlot
var slot2: OilSlot


func test_each_cue_has_its_own_bus() -> void:
	_spawn()
	for bus in BUSES:
		check(AudioServer.get_bus_index(bus) > 0, "bus %s exists" % bus)
	check_eq(audio.order_beep.bus, &"OrderBeep", "order beep bus")
	check_eq(audio.cook_beeps[slot1].bus, &"CookBeep", "cook beep bus")
	check_eq(audio.sizzles[slot1].bus, &"Sizzle", "sizzle bus")
	check_eq(audio.result.bus, &"Result", "result bus")
	check_eq(audio.burn.bus, &"Burn", "burn bus")
	for node: AudioStreamPlayer in audio.get_children():
		check(not node.playing, "%s is silent at the start" % node.bus)
	main.free()


func test_order_beep_when_a_ticket_appears() -> void:
	_spawn()
	book.add_order(true)
	check(not audio.order_beep.playing, "a fake ticket is silent")
	book.add_order()
	check(audio.order_beep.playing, "a new ticket beeps")
	main.free()


func test_sizzle_and_cook_beep_follow_the_oil() -> void:
	_spawn()
	_lower(slot1)
	var sizzle: AudioStreamPlayer = audio.sizzles[slot1]
	var beep: AudioStreamPlayer = audio.cook_beeps[slot1]
	check(sizzle.playing, "lowering starts the sizzle")
	check(not beep.playing, "no beep while cooking")
	audio._process(0.0)
	var quiet := sizzle.volume_db
	slot1._process(config.cook_time)
	audio._process(0.0)
	check(sizzle.volume_db > quiet, "the sizzle is louder at full cook progress")
	check(beep.playing, "a READY basket beeps")
	_lower(slot2)
	slot2._process(config.cook_time)
	check(audio.cook_beeps[slot2].playing, "the second ready slot beeps too")
	var beeping := audio.cook_beeps.values().filter(
		func(p: AudioStreamPlayer) -> bool: return p.playing
	)
	check_eq(beeping.size(), 2, "two ready slots, two beep players")
	slot1.interact(player)
	check(not beep.playing and not sizzle.playing, "lifting stops the beep and the sizzle")
	check(audio.cook_beeps[slot2].playing, "the other slot keeps beeping")
	main.free()


func test_burnt_basket_beeps_until_lifted() -> void:
	_spawn()
	_lower(slot1)
	slot1._process(config.cook_time + config.grace_window + config.overcook_limit)
	check_eq(slot1.basket.state, Basket.State.BURNT, "one large tick burns it")
	check(audio.cook_beeps[slot1].playing, "a BURNT basket beeps")
	slot1.interact(player)
	check(not audio.cook_beeps[slot1].playing, "lifting the burnt basket stops the beep")
	main.free()


func test_result_sounds_skip_fake_orders() -> void:
	_spawn()
	book.add_order(true)
	book.tick(config.order_time_limit)
	check(not audio.result.playing, "a fake order resolving is silent")
	book.add_order()
	book.tick(config.order_time_limit)
	check(audio.result.playing, "a failed order sounds")
	check(
		audio.result.stream == audio.result_streams[OrderBook.Result.FAIL], "the fail buzzer plays"
	)
	book.add_order()
	var carton := Basket.new(config)
	carton.add_fill(0.8)
	carton.lower()
	carton.tick(config.cook_time)
	carton.lift()
	carton.hang()
	carton.tick(config.drain_time)
	carton.tip()
	carton.salt()
	carton.scoop()
	check_eq(book.hand_off(carton).result, OrderBook.Result.PERFECT, "a perfect hand-off")
	check(audio.result.stream == audio.result_streams[OrderBook.Result.PERFECT], "the chime plays")
	check(audio.result.playing, "the chime is playing")
	main.free()


func test_burn_plays_on_its_bus() -> void:
	_spawn()
	player.burn(&"hot_oil")
	check(audio.burn.playing, "a burn hisses")
	main.free()


func _spawn() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	player = main.get_node("Player")
	config = main.config
	audio = main.get_node("AudioCues")
	book = main.get_node("OrderManager").book
	slot1 = main.get_node("Kitchen/OilSlot1")
	slot2 = main.get_node("Kitchen/OilSlot2")


func _lower(slot: OilSlot) -> void:
	var basket := Basket.new(config)
	basket.add_fill(0.8)
	player.held = basket
	slot.interact(player)
