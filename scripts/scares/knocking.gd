## The hot-water unit's pipes knock. Knock on the tank (E) and, once you stop,
## it knocks back one more time than you did. The host counts; every peer hears.
extends Scare

## The pipes' own knocks when it plays.
@export var knocks := 3
@export var knock_gap := 0.45
## Quiet after a player's last knock before the tank answers.
@export var answer_after := 1.5

## Host: the last answer's count, 0 before any.
var answered := 0

## Knocks still to sound on this peer.
var _queue := 0
var _wait := 0.0
## Host: knocks given since the last answer, and the quiet left before it.
var _given := 0
var _quiet := 0.0

@onready var tank: Interactable = $Tank


func play(_target: Node3D) -> void:
	_queue += knocks


func reset() -> void:
	_queue = 0
	_wait = 0.0
	_given = 0
	_quiet = 0.0


## Host: a player knocked on the tank.
func knocked() -> void:
	_given += 1
	_quiet = answer_after
	_knock.rpc(1)


func _process(delta: float) -> void:
	if _given > 0:
		_quiet -= delta
		if _quiet <= 0.0:
			answered = _given + 1
			_given = 0
			_knock.rpc(answered)
	_wait -= delta
	if _queue > 0 and _wait <= 0.0:
		_queue -= 1
		_wait = knock_gap
		sound(&"knock", tank.global_position + Vector3.UP * tank.size.y / 2.0)


@rpc("authority", "call_local", "reliable")
func _knock(count: int) -> void:
	_queue += count
