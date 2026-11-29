## Crosshair and the prompt of whatever the player is looking at.
extends CanvasLayer

@onready var player: Node = $"../Player"
@onready var prompt: Label = $Prompt


func _process(_delta: float) -> void:
	prompt.text = player.focused.prompt_text(player) if player.focused else ""
