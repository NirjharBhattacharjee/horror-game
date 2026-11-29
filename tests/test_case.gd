## Base class for tests. A test file extends this and defines `test_*` methods.
## Failures are recorded, not asserted: GDScript's `assert` does not fail a headless run.
class_name TestCase
extends RefCounted

## The SceneTree running the tests, so a test can add nodes or await frames.
var tree: SceneTree
var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


## Types are compared strictly: 1 and 1.0, or "a" and &"a", are not equal.
func check_eq(got: Variant, want: Variant, message: String) -> void:
	if typeof(got) != typeof(want) or got != want:
		failures.append("%s: got %s, want %s" % [message, var_to_str(got), var_to_str(want)])
