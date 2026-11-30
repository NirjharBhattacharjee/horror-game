extends TestCase


func test_shipped_config_is_valid() -> void:
	var config: GameConfig = load("res://config/game_config.tres")
	check_eq(config.validate(), PackedStringArray(), "shipped config problems")
	check_eq(config.default_port, 7777, "default port")
	check_eq(config.max_players, 4, "max players")


func test_bad_values_are_reported() -> void:
	var config := GameConfig.new()
	config.default_port = 0
	config.max_players = 0
	config.join_timeout = 0.0
	check_eq(config.validate().size(), 3, "every problem reported")
