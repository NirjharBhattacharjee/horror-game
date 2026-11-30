## The world root (Main) loading systems and handing their snapshots to joiners.
extends TestCase

const FIXTURES := "res://tests/fixtures/systems"


func test_scene_files_sorts_and_strips_remap() -> void:
	var got := preload("res://scripts/main.gd").scene_files(
		["b.tscn.remap", "a.tscn", "a.tscn.import", "notes.txt", "c.scn"]
	)
	check_eq(got, PackedStringArray(["a.tscn", "b.tscn", "c.scn"]), "scene files")


func test_no_systems_folder_loads_nothing() -> void:
	var main := _add_main()
	check_eq(main.systems.size(), 0, "no systems shipped yet")
	main.load_systems("res://no/such/dir")
	check_eq(main.systems.size(), 0, "a missing folder adds nothing")
	main.free()


func test_systems_load_as_children_sorted_by_file_name() -> void:
	var main := _add_main()
	main.load_systems(FIXTURES)
	var names: Array = main.systems.map(func(node: Node) -> StringName: return node.name)
	check_eq(names, [&"Zeta", &"Alpha"], "a_probe.tscn then b_probe.tscn")
	check(main.get_node_or_null("Systems/Alpha") != null, "a system is under Systems")
	check(
		main.get_node("Systems/Zeta").get_node_or_null("../Alpha") != null,
		"siblings find each other"
	)
	main.free()


func test_apply_snapshot_goes_to_the_named_system() -> void:
	var main := _add_main()
	main.load_systems(FIXTURES)
	main._apply_snapshot(&"Alpha", {"n": 3})
	check_eq(main.get_node("Systems/Alpha").data, {"n": 3}, "Alpha got its snapshot")
	check_eq(main.get_node("Systems/Zeta").applied, 0, "Zeta untouched")
	main._apply_snapshot(&"World", {"n": 4})
	main._apply_snapshot(&"Nobody", {"n": 5})
	check_eq(main.get_node("Systems/Alpha").applied, 1, "non-system names are ignored")
	main.free()


func test_show_menu_frees_systems() -> void:
	var main := _add_main()
	main.load_systems(FIXTURES)
	var alpha: Node = main.get_node("Systems/Alpha")
	main.show_menu("")
	check_eq(main.systems.size(), 0, "systems list cleared")
	check_eq(main.systems_root.get_child_count(), 0, "nothing left under Systems")
	await tree.process_frame
	check(not is_instance_valid(alpha), "the system is freed")
	main.load_systems(FIXTURES)
	check(main.get_node_or_null("Systems/Alpha") != null, "a new game reuses the names")
	main.free()


func _add_main() -> Node:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	return main
