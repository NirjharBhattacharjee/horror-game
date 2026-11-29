## Crosshair, the prompt of whatever the player is looking at, and the fill
## bar (with the full-portion zone marked) while the player fills at the chute.
extends CanvasLayer

@onready var player: Node = $"../Player"
@onready var chute: FryChute = $"../Kitchen/FryChute"
@onready var prompt: Label = $Prompt
@onready var fill_bar: Control = $FillBar
@onready var fill_level: Control = $FillBar/Level


func _ready() -> void:
	var zone: Control = $FillBar/Zone
	zone.anchor_left = owner.config.fill_min
	zone.anchor_right = owner.config.fill_max


func _process(_delta: float) -> void:
	prompt.text = player.focused.prompt_text(player) if player.focused else ""
	fill_bar.visible = chute.filling != null
	if chute.filling:
		fill_level.anchor_right = chute.filling.fill
