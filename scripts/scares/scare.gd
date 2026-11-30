## One scare: a scene in res://scenes/scares/ whose root extends this, with its
## own props. The Occupant system places it at its `scare_spot` markers and plays
## it on every peer. It changes nothing the rules can see.
class_name Scare
extends Node3D

const SFX := "res://scripts/audio/sfx.gd"

## The director's id for this scare, and the `scare` value of its markers.
@export var id := ""
## Needs no `scare_spot`: it plays at the target player, or where the house
## event that set it off happened.
@export var at_target := false

## The Occupant system that placed it.
var system: Node
## Where the house event that set it off happened (see `wants`), or where `aim`
## put it, else zero.
var spot := Vector3.ZERO


## Puts the scare at its markers (none when `at_target`).
func place(markers: Array[Node3D]) -> void:
	if not markers.is_empty():
		global_position = markers[0].global_position


## Host, before it plays: where it should play for `target` (null for none),
## sent to every peer as `spot`. Vector3.INF: nowhere fits, so it does not play.
func aim(_target: Node3D) -> Vector3:
	return Vector3.ZERO


## `target` is the player it is aimed at, or null.
func play(_target: Node3D) -> void:
	pass


## Back to how it was placed.
func reset() -> void:
	pass


## Host: whether the `Night` system's `world_event` `event` at `at` should play
## it. A scare that says yes is an `event` row in the director's table.
func wants(_event: String, _at: Vector3) -> bool:
	return false


## Plays an `Sfx` cue at `at`. Nothing when the sound set is not there.
func sound(cue: StringName, at: Vector3) -> void:
	if ResourceLoader.exists(SFX):
		load(SFX).play_3d(self, cue, at)
