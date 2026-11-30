## The Occupant's name for one run: one invented syllable from each list.
class_name NameGen
extends RefCounted

const FIRST: Array[String] = ["Mur", "Thul", "Vey", "Ush", "Gorv", "Ix"]
const MIDDLE: Array[String] = ["a", "ul", "eth", "o", "ir", "ya"]
const LAST: Array[String] = ["wen", "rax", "doth", "mek", "zul", "skel"]


## {"syllables": [first, middle, last], "name": the three joined}.
static func make(rng: RandomNumberGenerator) -> Dictionary:
	var syllables: Array[String] = []
	for list: Array[String] in [FIRST, MIDDLE, LAST]:
		syllables.append(list[rng.randi_range(0, list.size() - 1)])
	return {"syllables": syllables, "name": "".join(PackedStringArray(syllables))}
