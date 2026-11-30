## Something a player can look at and use with E. The acting peer runs the press
## and the hold; when the use completes it sends one request to the host, which
## checks it (Player.handle_request) and calls `use` there.
## Builds its own grey box (mesh and collision) of `size` on the node's origin,
## unless `size` is zero. A subclass that overrides `_ready` must call `super()`.
## Subclasses override `hold_time`, `can_use`, `use` and `prompt_text`.
class_name Interactable
extends StaticBody3D

const HIGHLIGHT_COLOR := Color(1.0, 0.85, 0.2, 0.35)
## Interactables' own physics layer: players bump into them and aim at them, but
## they never block the host's sight check (Player._can_see), which sees only the
## house on layer 1.
const LAYER := 4

static var _highlight: StandardMaterial3D

@export var label := ""
@export var size := Vector3(1.0, 0.9, 0.8)

var highlighted := false
## Seconds E has been held on this, on this peer.
var hold_progress := 0.0

var _sent := false


func _init() -> void:
	collision_layer = LAYER


func _ready() -> void:
	if size == Vector3.ZERO:
		return
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position.y = size.y / 2
	add_child(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position.y = size.y / 2
	add_child(shape)


## Seconds E must be held to use this; 0 means a press. Return a GameConfig value.
func hold_time() -> float:
	return 0.0


## Whether `player` may use this now. Checked on the acting peer and again on the host.
func can_use(_player: Node) -> bool:
	return true


## Host only: a request that passed every check.
func use(_player: Node) -> void:
	pass


func prompt_text(_player: Node) -> String:
	return "E: use %s" % label


## The hold so far, 0 to 1, for the progress ring.
func hold_fraction() -> float:
	return clampf(hold_progress / hold_time(), 0.0, 1.0) if hold_time() > 0.0 else 0.0


func interact(player: Node) -> void:
	hold_progress = 0.0
	_sent = false
	if hold_time() <= 0.0:
		_complete(player)


func interact_hold(player: Node, delta: float) -> void:
	if _sent or hold_time() <= 0.0:
		return
	if not can_use(player):
		hold_progress = 0.0
		return
	hold_progress += delta
	if hold_progress >= hold_time():
		_complete(player)


func interact_release(_player: Node) -> void:
	hold_progress = 0.0
	_sent = false


func set_highlighted(on: bool) -> void:
	highlighted = on
	if not _highlight:
		_highlight = StandardMaterial3D.new()
		_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight.albedo_color = HIGHLIGHT_COLOR
	for child in find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_overlay = _highlight if on else null


func _complete(player: Node) -> void:
	_sent = true
	if can_use(player):
		player.request_use(self)
