extends TestCase

const SHIPPED := preload("res://config/game_config.tres")


func test_shipped_config_is_valid() -> void:
	var config: GameConfig = SHIPPED
	check_eq(config.validate(), PackedStringArray(), "shipped config problems")
	check_eq(config.default_port, 7777, "default port")
	check_eq(config.max_players, 4, "max players")
	check_eq(config.possession_time_limit, 40.0, "a plan default")
	check_eq(config.dread_caps, PackedFloat32Array([0.5, 0.8, 1.0]), "dread caps")


func test_shipped_values_match_the_script_defaults() -> void:
	var shipped: GameConfig = SHIPPED
	var defaults := GameConfig.new()
	for prop in defaults.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			check_eq(shipped.get(prop["name"]), defaults.get(prop["name"]), prop["name"])


func test_bad_values_are_reported() -> void:
	var config := GameConfig.new()
	config.default_port = 0
	config.max_players = 0
	config.join_timeout = 0.0
	check_eq(config.validate().size(), 3, "every problem reported")


func test_times_must_be_positive_and_fractions_in_range() -> void:
	var config := GameConfig.new()
	config.seal_time = 0.0
	config.max_draggers = 0
	config.fling_keep = 1.5
	config.false_alarm_chance = -0.1
	check_eq(config.validate().size(), 4, "%s" % config.validate())


func test_dread_per_night_is_checked() -> void:
	var config := GameConfig.new()
	config.dread_caps = PackedFloat32Array([0.5, 0.2, 1.0])
	check_eq(config.validate().size(), 1, "a start above its cap")
	config.dread_caps = PackedFloat32Array([0.5])
	check_eq(config.validate().size(), 1, "one entry per night each")
	config.dread_caps = PackedFloat32Array([0.5, 0.8, 1.0])
	config.scare_gap_min = 60.0
	check_eq(config.validate().size(), 1, "min gap above max gap")
