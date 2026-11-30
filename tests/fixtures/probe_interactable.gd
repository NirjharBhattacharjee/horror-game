## A stand-in interactable for tests: counts host-side uses.
extends Interactable

var hold := 0.0
var allowed := true
var uses := 0


func hold_time() -> float:
	return hold


func can_use(_player: Node) -> bool:
	return allowed


func use(_player: Node) -> void:
	uses += 1
