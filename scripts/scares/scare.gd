## One scare: a scene in res://scenes/scares/ whose root extends this, with its
## own props. The Occupant system places it at its `scare_spot` markers and plays
## it on every peer. It changes nothing the rules can see.
class_name Scare
extends Node3D

const SFX := "res://scripts/audio/sfx.gd"

## The director's id for this scare, and the `scare` value of its markers.
@export var id := ""
## Plays at the target player, so it needs no `scare_spot`.
@export var at_target := false

## The Occupant system that placed it.
var system: Node


## Puts the scare at its markers (none when `at_target`).
func place(markers: Array[Node3D]) -> void:
	if not markers.is_empty():
		global_position = markers[0].global_position


## `target` is the player it is aimed at, or null.
func play(_target: Node3D) -> void:
	pass


## Back to how it was placed.
func reset() -> void:
	pass


## Plays an `Sfx` cue at `at`. Nothing when the sound set is not there.
func sound(cue: StringName, at: Vector3) -> void:
	if ResourceLoader.exists(SFX):
		load(SFX).play_3d(self, cue, at)
