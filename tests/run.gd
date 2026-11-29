## Headless test runner: tools/godot.sh --headless --script res://tests/run.gd
## Runs every `test_*` method in every res://tests/test_*.gd, one line per test.
## Any engine or script error fails the run: inside a test it fails that test,
## outside one (a file that fails to load) it fails the run.
## Exits 0 when all pass, 1 when any fails or none ran.
extends SceneTree

const TESTS_DIR := "res://tests"


## Counts every error the engine logs (parse, runtime, push_error), not warnings.
class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(
		_function: String,
		_file: String,
		_line: int,
		_code: String,
		_rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


var errors := ErrorCounter.new()
var passed := 0
var failed := 0


func _initialize() -> void:
	OS.add_logger(errors)
	_run.call_deferred()


func _run() -> void:
	var files := Array(DirAccess.get_files_at(TESTS_DIR))
	files.sort()
	for file: String in files:
		if file.begins_with("test_") and file.ends_with(".gd"):
			await _run_file(file)
	print("%d passed, %d failed" % [passed, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 or passed == 0 else 0)


func _run_file(file: String) -> void:
	var before := errors.count
	var script: GDScript = load(TESTS_DIR.path_join(file))
	if script == null or not script.can_instantiate() or errors.count > before:
		_fail(file, "load", ["the script failed to load"])
		return
	for method in script.get_script_method_list():
		var name: String = method["name"]
		if not name.begins_with("test_"):
			continue
		var test: Object = script.new()
		if not test is TestCase:
			_fail(file, name, ["the script does not extend TestCase"])
			return
		test.tree = self
		before = errors.count
		await test.call(name)
		var failures: PackedStringArray = test.failures
		if errors.count > before:
			failures.append("%d engine error(s) logged, see above" % (errors.count - before))
		if failures.is_empty():
			passed += 1
			print("PASS %s::%s" % [file, name])
		else:
			_fail(file, name, failures)


func _fail(file: String, name: String, failures: PackedStringArray) -> void:
	failed += 1
	print("FAIL %s::%s" % [file, name])
	for failure in failures:
		print("    " + failure)
