## A false alarm: the insects stop. Nothing else happens.
extends Scare

## How long the insects stay quiet.
@export var duration := 10.0


func play(_target: Node3D) -> void:
	if system:
		system.hush.emit(duration)
