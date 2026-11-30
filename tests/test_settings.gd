## The pause menu's settings save, load and apply, and leave the name alone.
extends TestCase

const PATH := "user://test_settings.cfg"


func _make() -> Settings:
	var settings := Settings.new()
	settings.path = PATH
	tree.root.add_child(settings)
	return settings


func _volume(bus: StringName) -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)))


func test_values_save_load_and_apply() -> void:
	DirAccess.remove_absolute(PATH)
	var file := ConfigFile.new()
	file.set_value("player", "name", "Ash")
	file.save(PATH)
	var settings := _make()
	check_eq(Settings.mouse_scale, 1.0, "default mouse")
	check_eq(_volume(&"Master"), 1.0, "default volume")
	settings.get_node("Mousesensitivity").value = 2.0
	settings.get_node("Worldvolume").value = 0.5
	settings.get_node("ReduceShake").button_pressed = true
	check_eq(Settings.mouse_scale, 2.0, "mouse applied")
	check(Settings.reduce_shake, "shake applied")
	check(absf(_volume(&"Footsteps") - 0.5) < 0.001, "footsteps follow World")
	check(absf(_volume(&"World") - 0.5) < 0.001, "world applied")
	settings.free()
	Settings.mouse_scale = 1.0
	Settings.reduce_shake = false
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"World"), 0.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Footsteps"), 0.0)
	settings = _make()
	check_eq(Settings.mouse_scale, 2.0, "mouse loaded")
	check(Settings.reduce_shake, "shake loaded")
	check(absf(_volume(&"World") - 0.5) < 0.001, "volume loaded and applied")
	check_eq(settings.get_node("Worldvolume").value, 0.5, "slider shows it")
	file = ConfigFile.new()
	file.load(PATH)
	check_eq(file.get_value("player", "name", ""), "Ash", "name kept")
	settings.volumes["World"] = 1.0
	settings.apply()
	settings.free()
	Settings.mouse_scale = 1.0
	Settings.reduce_shake = false
	DirAccess.remove_absolute(PATH)


func test_junk_values_are_clamped_or_defaulted() -> void:
	DirAccess.remove_absolute(PATH)
	var file := ConfigFile.new()
	file.set_value("controls", "mouse_scale", 50)
	file.set_value("view", "reduce_shake", "yes")
	file.set_value("audio", "master", -3)
	file.set_value("audio", "world", "loud")
	file.save(PATH)
	var settings := _make()
	check_eq(Settings.mouse_scale, Settings.MOUSE_MAX, "mouse clamped")
	check(not Settings.reduce_shake, "string shake ignored")
	check_eq(settings.volumes["Master"], 0.0, "volume clamped")
	check_eq(settings.volumes["World"], 1.0, "string volume defaulted")
	check(
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Master")) >= -80.0,
		"mute is finite"
	)
	settings.volumes["Master"] = 1.0
	settings.apply()
	settings.free()
	Settings.mouse_scale = 1.0
	DirAccess.remove_absolute(PATH)


func test_headless_uses_defaults() -> void:
	var settings := Settings.new()
	check_eq(settings.path, "", "no file when headless")
	settings.free()
