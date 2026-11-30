## The cue table: a cue name maps to its bus and one or more sound files.
## `Sfx.play_3d(parent, cue, position)` plays a random variant at a point,
## `Sfx.play(parent, cue)` plays one without a position. Each player frees itself when it
## finishes (loops never finish: the caller frees them). An unknown cue plays nothing and
## returns null, so gameplay can name cues before their files exist.
## Sources and licences: assets/CREDITS.md. Rebuild: tools/audio/build.sh.
class_name Sfx
extends RefCounted

const DIR := "res://assets/audio/"

## cue -> [bus, file, file, ...]. Paths are relative to DIR.
const CUES := {
	&"amb_insects": [&"Ambience", "amb/insects.ogg"],
	&"amb_wind": [&"Ambience", "amb/wind.ogg"],
	&"amb_fridge": [&"Ambience", "amb/fridge.ogg"],
	&"amb_room": [&"Ambience", "amb/room.ogg"],
	&"step_carpet":
	[
		&"Footsteps",
		"step/carpet_1.wav",
		"step/carpet_2.wav",
		"step/carpet_3.wav",
		"step/carpet_4.wav"
	],
	&"step_wood":
	[&"Footsteps", "step/wood_1.wav", "step/wood_2.wav", "step/wood_3.wav", "step/wood_4.wav"],
	&"step_tile":
	[&"Footsteps", "step/tile_1.wav", "step/tile_2.wav", "step/tile_3.wav", "step/tile_4.wav"],
	&"step_concrete":
	[
		&"Footsteps",
		"step/concrete_1.wav",
		"step/concrete_2.wav",
		"step/concrete_3.wav",
		"step/concrete_4.wav",
	],
	&"step_grass":
	[&"Footsteps", "step/grass_1.wav", "step/grass_2.wav", "step/grass_3.wav", "step/grass_4.wav"],
	&"possum": [&"World", "world/possum_1.wav", "world/possum_2.wav"],
	&"creak": [&"World", "world/creak_1.wav", "world/creak_2.wav", "world/creak_3.wav"],
	&"knock": [&"World", "world/knock_1.wav", "world/knock_2.wav", "world/knock_3.wav"],
	&"cabinet_shut": [&"World", "world/cabinet_shut.wav"],
	&"tape": [&"World", "world/tape.wav"],
	&"salt_pour": [&"World", "world/salt_pour.wav"],
	&"salt_burn": [&"World", "world/salt_burn.wav"],
	&"shutter": [&"World", "world/shutter.wav"],
	&"match": [&"World", "world/match.wav"],
	&"hatch": [&"World", "world/hatch.wav"],
	&"door": [&"World", "world/door.wav"],
	&"cloth": [&"World", "world/cloth.wav"],
	&"thud": [&"World", "world/thud.wav"],
	&"breath": [&"Voices", "voice/breath_1.wav", "voice/breath_2.wav"],
	&"whisper": [&"Voices", "voice/whisper_1.wav", "voice/whisper_2.wav"],
	&"scream": [&"Voices", "voice/scream_1.wav", "voice/scream_2.wav", "voice/scream_3.wav"],
	&"scream_low": [&"Voices", "voice/scream_low.wav"],
	&"stinger_hit": [&"Scares", "scare/stinger_hit_1.wav", "scare/stinger_hit_2.wav"],
	&"stinger_rise": [&"Scares", "scare/stinger_rise.wav"],
}


## Plays a variant of `cue` at `position` (global), as a child of `parent`:
## variant `variant` (from 0), or a random one when it is -1.
static func play_3d(
	parent: Node, cue: StringName, position: Vector3, variant := -1
) -> AudioStreamPlayer3D:
	if not CUES.has(cue):
		return null
	var player := AudioStreamPlayer3D.new()
	_setup(player, cue, variant)
	parent.add_child(player)
	player.global_position = position
	player.play()
	return player


## Plays a random variant of `cue` with no position, as a child of `parent`.
static func play(parent: Node, cue: StringName) -> AudioStreamPlayer:
	if not CUES.has(cue):
		return null
	var player := AudioStreamPlayer.new()
	_setup(player, cue)
	parent.add_child(player)
	player.play()
	return player


## How many files `cue` has; 0 for an unknown cue.
static func variants(cue: StringName) -> int:
	return CUES[cue].size() - 1 if CUES.has(cue) else 0


static func _setup(player: Node, cue: StringName, variant := -1) -> void:
	var entry: Array = CUES[cue]
	if variant < 0:
		variant = randi() % (entry.size() - 1)
	player.name = String(cue)
	player.bus = entry[0]
	player.stream = load(DIR + entry[1 + variant])
	player.finished.connect(player.queue_free)
