## A shadow lies on the stained carpet where a body would be. When a torch finds
## it, it slides away from the light and fades out.
extends Scare

@export var slide_speed := 1.5
@export var slide_distance := 1.2

var _slid := 0.0
## Across the floor, away from the torch that found it; zero until one does.
var _away := Vector3.ZERO

@onready var shadow: MeshInstance3D = $Shadow


func _ready() -> void:
	reset()


func play(_target: Node3D) -> void:
	reset()
	shadow.visible = true


func reset() -> void:
	shadow.visible = false
	shadow.position = Vector3.ZERO
	shadow.transparency = 0.0
	_slid = 0.0
	_away = Vector3.ZERO


## Away from the first lit torch that shines on it, across the floor, or zero.
func lit_from() -> Vector3:
	if system == null:
		return Vector3.ZERO
	for player: Player in system.players():
		var torch: SpotLight3D = player.flashlight
		var to := shadow.global_position - torch.global_position
		var aimed := (-torch.global_transform.basis.z).angle_to(to) < deg_to_rad(torch.spot_angle)
		if torch.visible and aimed and to.length() < torch.spot_range:
			var away := Vector3(to.x, 0.0, to.z)
			return away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	return Vector3.ZERO


func _process(delta: float) -> void:
	if not shadow.visible:
		return
	if _away == Vector3.ZERO:
		_away = lit_from()
		return
	_slid += slide_speed * delta
	shadow.position += _away * slide_speed * delta
	shadow.transparency = clampf(_slid / slide_distance, 0.0, 1.0)
	if _slid >= slide_distance:
		reset()
