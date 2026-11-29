## Crosshair, the prompt of whatever the player is looking at, the fill bar
## (with the full-portion zone marked) while the player fills at the chute, one
## ticket per order, the perfect/okay/fail counts, the end-of-shift summary,
## a red flash when the player is burned, and the pause menu. Esc opens the menu
## (freeing the mouse and pausing the tree) and closes it again; F11 toggles
## fullscreen at any time. The HUD runs while paused so the menu works.
extends CanvasLayer

const TICKET_COLORS := {
	OrderBook.Result.PENDING: Color(0.15, 0.15, 0.15, 0.85),
	OrderBook.Result.PERFECT: Color(0.2, 0.6, 0.2, 0.85),
	OrderBook.Result.OKAY: Color(0.75, 0.65, 0.15, 0.85),
	OrderBook.Result.FAIL: Color(0.7, 0.15, 0.15, 0.85),
}

## Seconds a resolved ticket stays on screen. Presentation only.
@export var ticket_linger := 3.0
## Seconds the red burn flash takes to fade. Presentation only.
@export var flash_time := 0.5

## Full-screen red overlay, faded out over `flash_time` after a burn.
var flash := ColorRect.new()
## Pause overlay: clicking it outside the buttons resumes.
var menu := ColorRect.new()
var fullscreen_button := Button.new()
var _flash_left := 0.0

@onready var player: Node = $"../Player"
@onready var chute: FryChute = $"../Kitchen/FryChute"
@onready var orders: OrderManager = $"../OrderManager"
@onready var crosshair: Control = $Crosshair
@onready var prompt: Label = $Prompt
@onready var fill_bar: Control = $FillBar
@onready var fill_level: Control = $FillBar/Level
@onready var tickets: Container = $Tickets
@onready var counts: Label = $Counts
@onready var summary: Control = $Summary
@onready var summary_text: Label = $Summary/Text


## One order's ticket: a label and a countdown bar, recoloured once resolved.
class Ticket:
	extends ColorRect
	var order: OrderBook.Order
	## Seconds left on screen once resolved.
	var linger: float
	var label := Label.new()
	var bar := ColorRect.new()

	func _init(for_order: OrderBook.Order, linger_time: float) -> void:
		order = for_order
		linger = linger_time
		custom_minimum_size = Vector2(260, 44)
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.offset_left = 8
		add_child(label)
		bar.anchor_top = 0.85
		bar.anchor_bottom = 1.0
		add_child(bar)


func _ready() -> void:
	var zone: Control = $FillBar/Zone
	zone.anchor_left = owner.config.fill_min
	zone.anchor_right = owner.config.fill_max
	flash.color = Color(0.8, 0.0, 0.0, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	_build_menu()
	player.burned.connect(func(_cause: StringName) -> void: _flash_left = flash_time)
	orders.book.order_added.connect(
		func(order: OrderBook.Order) -> void: tickets.add_child(Ticket.new(order, ticket_linger))
	)


func _build_menu() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hint := Label.new()
	hint.text = "Esc: menu · F11 / Ctrl+Cmd+F / Alt+Enter: fullscreen"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(16, -36)
	add_child(hint)
	menu.visible = false
	menu.color = Color(0, 0, 0, 0.6)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				resume()
	)
	add_child(menu)
	var buttons := VBoxContainer.new()
	buttons.set_anchors_preset(Control.PRESET_CENTER)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BOTH
	buttons.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.add_child(buttons)
	var resume_button := Button.new()
	resume_button.text = "Resume"
	resume_button.pressed.connect(resume)
	fullscreen_button.pressed.connect(toggle_fullscreen)
	var quit_button := Button.new()
	quit_button.text = "Quit"
	quit_button.pressed.connect(get_tree().quit)
	for button: Button in [resume_button, fullscreen_button, quit_button]:
		button.custom_minimum_size = Vector2(200, 40)
		buttons.add_child(button)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		toggle_fullscreen()
	elif event.is_action_pressed(&"ui_cancel"):
		if menu.visible:
			resume()
		else:
			pause()
	else:
		return
	get_viewport().set_input_as_handled()


## Frees the mouse, pauses the tree and shows the menu.
func pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.visible = true
	crosshair.visible = false
	_update_fullscreen_text()


## Hides the menu, unpauses the tree and captures the mouse.
func resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	menu.visible = false
	crosshair.visible = true


func toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN
	)
	_update_fullscreen_text()


func _update_fullscreen_text() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_button.text = "Windowed" if full else "Fullscreen"


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_flash_left = maxf(_flash_left - delta, 0.0)
	flash.color.a = 0.6 * _flash_left / flash_time if flash_time > 0.0 else 0.0
	prompt.text = player.focused.prompt_text(player) if player.focused else ""
	fill_bar.visible = chute.filling != null
	if chute.filling:
		fill_level.anchor_right = chute.filling.fill
	for ticket: Ticket in tickets.get_children():
		_update_ticket(ticket, delta)
	var c := orders.book.counts()
	var tally := "Perfect %d   Okay %d   Fail %d" % [c[&"perfect"], c[&"okay"], c[&"fail"]]
	counts.text = tally
	summary.visible = orders.shift_over
	summary_text.text = "Shift over\n\n%s\n\nR: restart" % tally


func _update_ticket(ticket: Ticket, delta: float) -> void:
	var order := ticket.order
	ticket.color = TICKET_COLORS[order.result]
	if order.result == OrderBook.Result.PENDING:
		ticket.label.text = "Order %d   %d s" % [order.id, ceili(order.time_left)]
		ticket.bar.anchor_right = order.time_left / owner.config.order_time_limit
		return
	ticket.linger -= delta
	if ticket.linger <= 0.0:
		ticket.free()
		return
	ticket.bar.visible = false
	var text := "Order %d: %s" % [order.id, OrderBook.Result.keys()[order.result]]
	if not order.flaws.is_empty():
		text += " (%s)" % ", ".join(PackedStringArray(order.flaws)).replace("_", " ")
	ticket.label.text = text
