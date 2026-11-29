extends TestCase


func test_shipped_config_is_valid() -> void:
	var config := load("res://config/game_config.tres") as GameConfig
	check(config != null, "game_config.tres loads as a GameConfig")
	if config != null:
		check_eq(config.validate(), PackedStringArray(), "shipped config problems")


func test_defaults_are_valid() -> void:
	check_eq(GameConfig.new().validate(), PackedStringArray(), "default config problems")


func test_rejects_bad_values() -> void:
	var cases := {
		"cook_time": 0.0,
		"grace_window": -1.0,
		"overcook_limit": 0.0,
		"burn_stun_time": 0.0,
		"fill_rate": 0.0,
		"first_order_delay": -0.5,
		"drain_time": -0.1,
		"fill_min": 0.0,
		"fill_max": 1.1,
		"second_order_cook_fraction": 1.1,
	}
	for key: String in cases:
		var config := GameConfig.new()
		config.set(key, cases[key])
		check_eq(config.validate().size(), 1, "problems with %s = %s" % [key, cases[key]])
	_check_problems({"second_order_cook_fraction": -0.1}, 1)
	# Also shorter than cook_time.
	_check_problems({"order_time_limit": 0.0}, 2)
	_check_problems({"fill_min": 0.9, "fill_max": 0.9}, 1)
	_check_problems({"fill_min": 0.8, "fill_max": 0.7}, 1)
	_check_problems({"order_time_limit": 20.0, "cook_time": 20.0}, 1)
	_check_problems({"order_time_limit": 20.0, "cook_time": 30.0}, 1)


func test_accepts_edge_values() -> void:
	_check_problems({"drain_time": 0.0}, 0)
	_check_problems({"fill_max": 1.0}, 0)
	_check_problems({"second_order_cook_fraction": 0.0}, 0)
	_check_problems({"second_order_cook_fraction": 1.0}, 0)


func _check_problems(values: Dictionary, want: int) -> void:
	var config := GameConfig.new()
	for key: String in values:
		config.set(key, values[key])
	check_eq(config.validate().size(), want, "problems with %s" % values)
