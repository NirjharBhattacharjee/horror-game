## A stand-in system for tests: snapshot() returns `data`, apply_snapshot stores it.
extends Node

var data := {}
var applied := 0


func snapshot() -> Dictionary:
	return data


func apply_snapshot(snap: Dictionary) -> void:
	data = snap
	applied += 1
