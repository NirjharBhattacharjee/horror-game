class_name Settings
extends VBoxContainer
## The pause menu's settings: mouse, volumes and camera shake. Kept in the same
## file as the menu's name, which it leaves alone, and applied at start.
##
## Muffled sounds (behind a wall) play on a `Muffled<bus>` bus that sends to
## their own bus, so the category sliders reach them too.

## Slider label -> the buses it sets.
const VOLUMES := {
	"Master": [&"Master"],
	"Ambience": [&"Ambience", &"Drone"],
	"World": [&"World", &"Footsteps"],
	"Voices": [&"Voices"],
	"Scares": [&"Scares"],
}
## The mouse slider scales the player's `mouse_sensitivity` by this much at its ends.
const MOUSE_MIN := 0.25
const MOUSE_MAX := 3.0

## Read by the player: multiplies its `mouse_sensitivity`.
static var mouse_scale := 1.0
## Read by the possession view: true drops the roll and shake, keeps the red edges.
static var reduce_shake := false

## The file these live in; empty means defaults, never saved. Headless runs
## (tests, CI) use defaults so a player's file can't change them.
var path := "" if DisplayServer.get_name() == "headless" else "user://settings.cfg"
## Label -> linear volume 0..1.
var volumes := {}

var _mouse: HSlider
var _sliders := {}
var _shake: CheckBox


func _ready() -> void:
	_mouse = _slider("Mouse sensitivity", MOUSE_MIN, MOUSE_MAX)
	for label: String in VOLUMES:
		_sliders[label] = _slider(label + " volume", 0.0, 1.0)
	_shake = CheckBox.new()
	_shake.name = "ReduceShake"
	_shake.text = "Reduce camera shake"
	add_child(_shake)
	load_settings()
	_mouse.value_changed.connect(func(_v: float) -> void: _changed())
	for slider: HSlider in _sliders.values():
		slider.value_changed.connect(func(_v: float) -> void: _changed())
	_shake.toggled.connect(func(_on: bool) -> void: _changed())


## Reads the file (missing keys keep their defaults), applies it and shows it.
func load_settings() -> void:
	var file := ConfigFile.new()
	if path:
		file.load(path)
	mouse_scale = _number(file.get_value("controls", "mouse_scale", 1.0), 1.0, MOUSE_MIN, MOUSE_MAX)
	var shake: Variant = file.get_value("view", "reduce_shake", false)
	reduce_shake = shake is bool and shake
	for label: String in VOLUMES:
		volumes[label] = _number(file.get_value("audio", label.to_lower(), 1.0), 1.0, 0.0, 1.0)
	apply()
	_mouse.set_value_no_signal(mouse_scale)
	for label: String in _sliders:
		_sliders[label].set_value_no_signal(volumes[label])
	_shake.set_pressed_no_signal(reduce_shake)


## Writes these settings into the file, keeping whatever else is there.
func save_settings() -> void:
	if not path:
		return
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("controls", "mouse_scale", mouse_scale)
	file.set_value("view", "reduce_shake", reduce_shake)
	for label: String in VOLUMES:
		file.set_value("audio", label.to_lower(), volumes[label])
	file.save(path)


## Sets the bus volumes.
func apply() -> void:
	for label: String in VOLUMES:
		for bus: StringName in VOLUMES[label]:
			var index := AudioServer.get_bus_index(bus)
			if index >= 0:
				AudioServer.set_bus_volume_db(index, maxf(linear_to_db(volumes[label]), -80.0))


## A number from the file, clamped; anything else is the default.
static func _number(value: Variant, fallback: float, low: float, high: float) -> float:
	if value is float or value is int:
		return clampf(value, low, high)
	return fallback


func _changed() -> void:
	mouse_scale = _mouse.value
	reduce_shake = _shake.button_pressed
	for label: String in _sliders:
		volumes[label] = _sliders[label].value
	apply()
	save_settings()


func _slider(text: String, low: float, high: float) -> HSlider:
	var label := Label.new()
	label.text = text
	add_child(label)
	var slider := HSlider.new()
	slider.name = text.replace(" ", "")
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	add_child(slider)
	return slider
