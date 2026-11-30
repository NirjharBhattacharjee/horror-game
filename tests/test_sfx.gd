extends TestCase

const AUDIO_DIR := "res://assets/audio"
const CREDITS := "res://assets/CREDITS.md"
const BUSES: Array[StringName] = [
	&"Ambience", &"World", &"Footsteps", &"Voices", &"Scares", &"Drone"
]


func test_every_audio_file_has_a_credits_row_and_back() -> void:
	var files := _audio_files(AUDIO_DIR)
	var rows := _credited_paths()
	check(not files.is_empty(), "assets/audio has files")
	for file in files:
		check(file in rows, "%s has a credits row" % file)
	for row in rows:
		check(row in files, "credits row %s has a file" % row)


func test_every_cue_loads() -> void:
	for cue: StringName in Sfx.CUES:
		var entry: Array = Sfx.CUES[cue]
		check(entry[0] in BUSES, "%s uses a known bus" % cue)
		check(entry.size() > 1, "%s has a file" % cue)
		for i in range(1, entry.size()):
			check(load(Sfx.DIR + entry[i]) is AudioStream, "%s loads %s" % [cue, entry[i]])


func test_beds_and_scream_low_loop() -> void:
	for cue: StringName in [&"amb_insects", &"amb_wind", &"amb_fridge", &"amb_room"]:
		var ogg: AudioStreamOggVorbis = load(Sfx.DIR + Sfx.CUES[cue][1])
		check(ogg.loop, "%s loops" % cue)
	var low: AudioStreamWAV = load(Sfx.DIR + Sfx.CUES[&"scream_low"][1])
	check_eq(low.loop_mode, AudioStreamWAV.LOOP_FORWARD, "scream_low loops")
	for file: String in Sfx.CUES[&"scream"].slice(1):
		var take: AudioStreamWAV = load(Sfx.DIR + file)
		check_eq(take.loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s plays once" % file)


func test_buses_exist() -> void:
	for bus in BUSES:
		var index := AudioServer.get_bus_index(bus)
		check(index > 0, "bus %s exists" % bus)
		if index > 0:
			check_eq(AudioServer.get_bus_send(index), &"Master", "%s sends to Master" % bus)


func test_unknown_cue_plays_nothing() -> void:
	var parent := Node3D.new()
	tree.root.add_child(parent)
	check(Sfx.play(parent, &"no_such_cue") == null, "play returns null")
	check(Sfx.play_3d(parent, &"no_such_cue", Vector3.ZERO) == null, "play_3d returns null")
	check_eq(parent.get_child_count(), 0, "nothing was added")
	parent.free()


func test_cue_plays_on_its_bus() -> void:
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var flat := Sfx.play(parent, &"stinger_hit")
	check_eq(flat.bus, &"Scares", "flat cue bus")
	check(flat.playing, "flat cue is playing")
	var spot := Vector3(1, 2, 3)
	var placed := Sfx.play_3d(parent, &"creak", spot)
	check_eq(placed.bus, &"World", "3D cue bus")
	check(placed.playing, "3D cue is playing")
	check(placed.global_position.is_equal_approx(spot), "3D cue is at its position")
	check_eq(parent.get_child_count(), 2, "both players are children")
	var stream := flat.stream
	parent.free()
	# The audio thread lets go of a freed player's playback a few frames later.
	# Wait for it, so the stream is not reported as leaked at exit.
	for i in 1000:
		if stream.get_reference_count() == 1:
			break
		await tree.process_frame
	check_eq(stream.get_reference_count(), 1, "the playback was released")


func _audio_files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_audio_files(dir.path_join(sub)))
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in ["wav", "ogg"]:
			out.append(dir.path_join(file).trim_prefix("res://"))
	return out


## The first cell of each table row in CREDITS.md that names a file under assets/audio/.
func _credited_paths() -> PackedStringArray:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(CREDITS).split("\n"):
		var cells := line.split("|")
		if cells.size() > 2:
			var path := cells[1].strip_edges().trim_prefix("`").trim_suffix("`")
			if path.begins_with("assets/audio/"):
				out.append(path)
	return out
