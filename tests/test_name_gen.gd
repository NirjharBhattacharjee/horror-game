## NameGen with seeded generators.
extends TestCase


func _make(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return NameGen.make(rng)


func test_same_seed_same_name() -> void:
	check_eq(_make(7), _make(7), "seed 7 twice")


func test_seeds_can_differ() -> void:
	var names := {}
	for seed_value in 20:
		names[_make(seed_value).name] = true
	check(names.size() > 1, "twenty seeds give more than one name")


func test_always_three_syllables_joined() -> void:
	for seed_value in 50:
		var made := _make(seed_value)
		var syllables: Array = made.syllables
		check_eq(syllables.size(), 3, "three syllables")
		check(syllables[0] in NameGen.FIRST, "first from FIRST")
		check(syllables[1] in NameGen.MIDDLE, "middle from MIDDLE")
		check(syllables[2] in NameGen.LAST, "last from LAST")
		check_eq(made.name, "".join(PackedStringArray(syllables)), "the name joins them")
