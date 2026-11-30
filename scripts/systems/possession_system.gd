## The Possession system: one possession at a time, begun on the host by
## `start(peer_id)` (the Occupant calls it). The host ticks the `Possession`
## rule, counts who drags, spends salt, checks the name, and sets the victim
## `DOWN` on `taken`, or wakes them at a spawn point when nobody else is free.
## Every peer shows the rescue bar and plays the scream at the victim. Only the
## victim's own peer moves its body (rise, fling, drop), so authority over a
## player never changes hands.
## Each player carries a `Rescue` handle on collision layer 2, which the
## crosshair sees and bodies pass through. Press interact on a possessed player
## to throw salt (with a charge) or hold to drag; hold on a downed one to revive.
## The victim mashes interact to struggle; rescuers hold speak to say the name.
extends Node


## The interactable on every player. Forwards uses to the system.
class Rescue:
	extends Interactable

	var system: Node
	var victim: Player

	func hold_time() -> float:
		return system.config.revive_time if victim.state == Player.State.DOWN else 0.0

	func can_use(player: Node) -> bool:
		return player != victim and victim.state != Player.State.FREE

	func prompt_text(player: Node) -> String:
		if victim.state == Player.State.DOWN:
			return "Hold E: revive %s" % victim.player_name
		if victim.state != Player.State.POSSESSED:
			return ""
		if player.salt_charges > 0:
			return "E: throw salt at %s (%d left)" % [victim.player_name, player.salt_charges]
		return "Hold E: drag %s down" % victim.player_name

	func use(player: Node) -> void:
		system.rescue(player, victim)

	func interact_release(player: Node) -> void:
		super(player)
		system.request_stop_drag()


const SFX := "res://scripts/audio/sfx.gd"
const HANDLE_LAYER := 2
## The player capsule's height, for pinning the body under a ceiling.
const BODY_HEIGHT := 1.8
## A second fling ray this high, under window sills.
const KNEE_HEIGHT := 0.3
## What a refused name says on the speaker's screen.
const REFUSALS := {
	"nobody to free": "Nobody to free",
	"name unknown": "You don't know its name yet",
	"cooldown": "Too soon to say it again",
	"too far": "Too far away to be heard",
}

## Furthest a fling throws the body; a wall stops it sooner.
@export var fling_distance := 3.0
## Metres per second of a fling and of the drop when taken.
@export var throw_speed := 8.0
## Seconds a flung body lies on the floor before it rises again.
@export var fling_rest := 0.8
## Gap between the head and the ceiling while pinned.
@export var ceiling_gap := 0.1
## How high the body rises where no ceiling is found (outdoors).
@export var open_rise := 1.5
## How long a refused name's reason stays on screen.
@export var refusal_time := 2.5
@export_group("Victim view")
## Seconds the victim's view takes to blend in and out.
@export var fx_fade := 0.6
## Camera shake in metres at no rescue progress and at full progress.
@export var shake_min := 0.01
@export var shake_max := 0.05
## How far the pinned view tips down past level, in radians.
@export var look_down := 1.2
## The slow roll: its widest tilt in radians and its speed in radians per second.
@export var roll_max := 0.35
@export var roll_speed := 0.6
## The jolt on a fling: extra shake in metres, and how fast it dies away per second.
@export var jolt := 0.25
@export var jolt_decay := 4.0
## The red edges: strongest alpha, weakest alpha, and pulses per second.
@export var vignette_max := 0.85
@export var vignette_min := 0.45
@export var vignette_pulse := 1.5
## How far teammates see a possessed body jitter, in metres.
@export var jitter := 0.04

var config: GameConfig
## Host only: the running possession, or null.
var possession: Possession
## Every peer: the victim's peer id, 0 when nobody is possessed.
var victim_id := 0
## Every peer: the rescue progress the bar shows.
var progress := 0.0
## Host only: peer ids holding on to the victim (the values are unused).
var draggers := {}
## Host only: seconds until the crew may say the name again.
var name_cooldown_left := 0.0
var rng := RandomNumberGenerator.new()

var _main: Node
var _sfx: GDScript
## The scream on the victim while one is possessed: a take, and the looping low layer.
var _take: Node
var _low: Node
var _last_take := -1
var _rise_left := 0.0
var _speak_held := 0.0
var _refusal_left := 0.0
## The victim's view: blend 0..1, time for the roll and pulse, and the jolt left.
var _fx := 0.0
var _fx_time := 0.0
var _jolt_left := 0.0
## Whether the camera was last posed by the view, so it is reset only once.
var _view_on := false

@onready var hud: CanvasLayer = $Hud
@onready var bar: ProgressBar = $Hud/Bar
@onready var hint: Label = $Hud/Hint
@onready var vignette: TextureRect = $Hud/Vignette


func _ready() -> void:
	_main = get_node_or_null("../..")
	config = _main.config if _main and "config" in _main else GameConfig.new()
	if ResourceLoader.exists(SFX):
		_sfx = load(SFX)
	rng.randomize()


func snapshot() -> Dictionary:
	return {"victim_id": victim_id, "progress": progress}


func apply_snapshot(data: Dictionary) -> void:
	victim_id = data.get("victim_id", 0)
	progress = data.get("progress", 0.0)


## Host only: possesses peer `peer_id`'s player. False when one is running or
## that player is missing or not free.
func start(peer_id: int) -> bool:
	var victim := _player(peer_id)
	if not multiplayer.is_server() or possession or victim == null:
		return false
	if victim.state != Player.State.FREE:
		return false
	possession = Possession.new(config)
	possession.flung.connect(_on_flung)
	possession.freed.connect(_on_freed)
	possession.taken.connect(_on_taken)
	draggers.clear()
	victim.state = Player.State.POSSESSED
	_begin.rpc(peer_id)
	return true


## Host only: drops any running possession without an outcome (a night restart).
func cancel() -> void:
	possession = null
	draggers.clear()
	if victim_id != 0:
		_finish.rpc(victim_id, false, Vector3.ZERO, false)


## Host only: `rescuer` used `victim`'s handle (reach, sight and state already checked).
func rescue(rescuer: Player, victim: Player) -> void:
	if victim.state == Player.State.DOWN:
		victim.state = Player.State.FREE
		_revive.rpc(victim.peer_id())
	elif possession and victim.peer_id() == victim_id:
		if rescuer.salt_charges > 0:
			rescuer.salt_charges -= 1
			possession.salt()
		else:
			draggers[rescuer.peer_id()] = true


## Host only: the victim, peer `peer`, mashed interact.
func struggle(peer: int) -> void:
	if possession and peer == victim_id:
		possession.struggle(_anyone_free(peer))


## Host only: `speaker` held speak long enough. Returns why it was refused, or "".
func say_name(speaker: Player) -> String:
	if possession == null or speaker.state != Player.State.FREE:
		return "nobody to free"
	var night := get_node_or_null("../Night")
	if night == null or not night.name_known():
		return "name unknown"
	if name_cooldown_left > 0.0:
		return "cooldown"
	var victim := _player(victim_id)
	if speaker.global_position.distance_to(victim.global_position) > config.name_range:
		return "too far"
	name_cooldown_left = config.name_cooldown
	possession.say_name()
	return ""


## The acting peer let go of a victim it was dragging.
func request_stop_drag() -> void:
	_stop_drag.rpc_id(1)


func _process(delta: float) -> void:
	var players := _players()
	if players == null:
		return
	_attach_handles(players)
	_show(players, delta)
	if multiplayer.is_server():
		_host_tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	if victim_id != 0 and victim_id == multiplayer.get_unique_id() and _captured():
		if event.is_action_pressed(&"interact"):
			_struggle.rpc_id(1)


func _host_tick(delta: float) -> void:
	name_cooldown_left = maxf(name_cooldown_left - delta, 0.0)
	if possession == null:
		return
	var victim := _player(victim_id)
	if victim == null:
		_finish.rpc(victim_id, false, Vector3.ZERO, false)
		_end(&"left")
		return
	for id: int in draggers.keys():
		var rescuer := _player(id)
		if rescuer == null or rescuer.state != Player.State.FREE or _too_far(rescuer, victim):
			draggers.erase(id)
	possession.tick(delta, draggers.size())
	if possession:
		_show_progress.rpc(possession.progress)


## Every peer: the bar, the scream, the victim's rise after a fling, the speak hold.
func _show(players: Node, delta: float) -> void:
	_refusal_left -= delta
	hud.visible = victim_id != 0 or _refusal_left > 0.0
	bar.visible = victim_id != 0
	bar.value = progress
	_keep_screaming()
	var me := players.get_node_or_null(str(multiplayer.get_unique_id())) as Player
	_victim_view(me, delta)
	_jitter(players, me)
	if me == null or victim_id == 0:
		_speak_held = 0.0
		return
	if me.peer_id() == victim_id:
		hint.text = "Mash E to struggle"
		if _rise_left > 0.0:
			_rise_left -= delta
			if _rise_left <= 0.0:
				me.pin_to(_ceiling(me))
		return
	if _refusal_left <= 0.0:
		hint.text = "Drag them down, throw salt, or hold V to say the name"
	if me.state == Player.State.FREE and _captured() and Input.is_action_pressed(&"speak"):
		var before := _speak_held
		_speak_held += delta
		if before < config.name_speak_time and _speak_held >= config.name_speak_time:
			_say_name.rpc_id(1)
	else:
		_speak_held = 0.0


## The victim's own camera: pinned looking down with a slow roll, shaking harder
## as the rescue fills, jolted sideways by each fling, with red edges that pulse.
## Only the Camera node moves (it is not synced); the body and Head stay where
## they are. On release the camera snaps level at once and only the edges fade.
func _victim_view(me: Player, delta: float) -> void:
	var on := me != null and me.state == Player.State.POSSESSED
	var step := delta / fx_fade if fx_fade > 0.0 else 1.0
	_fx = clampf(_fx + (step if on else -step), 0.0, 1.0)
	_jolt_left = maxf(_jolt_left - jolt_decay * delta, 0.0)
	vignette.visible = _fx > 0.0
	if me == null:
		return
	if _fx == 0.0:
		_fx_time = 0.0
	var pulse := 0.5 + 0.5 * sin(_fx_time * TAU * vignette_pulse)
	vignette.modulate.a = _fx * lerpf(vignette_min, vignette_max, pulse)
	if not on:
		if _view_on:
			_jolt_left = 0.0
			me.camera.transform = Transform3D.IDENTITY
		_view_on = false
		return
	_view_on = true
	_fx_time += delta
	var pitch := lerpf(0.0, -look_down - me.head.rotation.x, _fx)
	if Settings.reduce_shake:
		me.camera.rotation = Vector3(pitch, 0.0, 0.0)
		me.camera.position = Vector3.ZERO
		return
	var shake := lerpf(shake_min, shake_max, progress)
	me.camera.rotation = Vector3(pitch, 0.0, _fx * roll_max * sin(_fx_time * roll_speed))
	var x := rng.randf_range(-1, 1) * (shake + _jolt_left)
	me.camera.position = _fx * Vector3(x, rng.randf_range(-1, 1) * shake, 0)


## Everyone else's possessed body shivers in place (the mesh only).
func _jitter(players: Node, me: Player) -> void:
	for player: Player in players.get_children():
		if player == me or not player.is_node_ready():
			continue
		var off := Vector2.ZERO
		if player.state == Player.State.POSSESSED:
			off = jitter * Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		player.body.position.x = off.x
		player.body.position.z = off.y


func _attach_handles(players: Node) -> void:
	for player: Player in players.get_children():
		if player.has_node(^"Rescue") or not player.is_node_ready():
			continue
		var handle := Rescue.new()
		handle.name = "Rescue"
		handle.size = Vector3.ZERO
		handle.system = self
		handle.victim = player
		handle.collision_layer = HANDLE_LAYER
		handle.collision_mask = 0
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = BODY_HEIGHT
		shape.shape = capsule
		shape.position.y = BODY_HEIGHT / 2
		handle.add_child(shape)
		player.add_child(handle)
		player.ray.add_exception(handle)


## The scream runs for the whole possession: `scream_low` loops on the victim,
## and over it one take after another, never the same take twice running.
func _keep_screaming() -> void:
	if victim_id == 0 or _sfx == null:
		return
	var victim := _player(victim_id)
	if victim == null:
		return
	var at := victim.head.global_position
	if not is_instance_valid(_low):
		_low = _sfx.play_3d(victim, &"scream_low", at)
	if is_instance_valid(_take) and not _take.is_queued_for_deletion():
		return
	var count: int = _sfx.variants(&"scream")
	if count == 0:
		return
	var pick := rng.randi_range(0, count - 1)
	if count > 1 and _last_take >= 0:
		pick = (_last_take + rng.randi_range(1, count - 1)) % count
	_last_take = pick
	_take = _sfx.play_3d(victim, &"scream", at, pick)


func _stop_scream() -> void:
	for layer: Node in [_take, _low]:
		if is_instance_valid(layer):
			layer.queue_free()
	_take = null
	_low = null


func _on_flung() -> void:
	var victim := _player(victim_id)
	if victim:
		_fling.rpc(victim_id, _fling_point(victim))


func _on_freed(how: StringName) -> void:
	var id := victim_id
	_player(id).state = Player.State.FREE
	var at: Variant = _lone_wake(id) if how == &"struggled" else null
	_finish.rpc(id, false, at if at != null else Vector3.ZERO, at != null)
	_end(how)


## Dropped, and down until revived; with nobody else free to revive them, they
## wake at a spawn point instead.
func _on_taken() -> void:
	var id := victim_id
	var at: Variant = _lone_wake(id)
	_player(id).state = Player.State.DOWN if at == null else Player.State.FREE
	_finish.rpc(id, at == null, at if at != null else Vector3.ZERO, at != null)
	_end(&"taken")


## A random spawn point when nobody but `id` is free, else null.
func _lone_wake(id: int) -> Variant:
	var points: Array = _main._spawn_points() if _main and _main.has_method("_spawn_points") else []
	if _anyone_free(id) or points.is_empty():
		return null
	return points[rng.randi_range(0, points.size() - 1)].global_position


## Host only: clears the possession and tells the Occupant, when there is one.
func _end(how: StringName) -> void:
	possession = null
	draggers.clear()
	var occupant := get_node_or_null("../Occupant")
	if occupant and occupant.has_method("possession_ended"):
		occupant.possession_ended(how)


@rpc("authority", "call_local", "reliable")
func _begin(peer_id: int) -> void:
	victim_id = peer_id
	progress = 0.0
	var victim := _player(peer_id)
	if victim and victim.is_multiplayer_authority():
		victim.set_controlled(true)
		victim.pin_to(_ceiling(victim))


@rpc("authority", "call_local", "reliable")
func _fling(peer_id: int, at: Vector3) -> void:
	var victim := _player(peer_id)
	if victim and victim.is_multiplayer_authority():
		victim.pin_to(at, throw_speed)
		_rise_left = fling_rest
		_jolt_left = jolt


@rpc("authority", "call_local", "reliable")
func _finish(peer_id: int, down: bool, at: Vector3, teleport: bool) -> void:
	victim_id = 0
	progress = 0.0
	_rise_left = 0.0
	_stop_scream()
	var victim := _player(peer_id)
	if victim == null or not victim.is_multiplayer_authority():
		return
	if down:
		victim.pin_to(_floor(victim, victim.global_position), throw_speed)
		return
	if teleport:
		victim.global_position = at
	victim.set_controlled(false)


@rpc("authority", "call_local", "reliable")
func _revive(peer_id: int) -> void:
	var victim := _player(peer_id)
	if victim and victim.is_multiplayer_authority():
		victim.set_controlled(false)


@rpc("authority", "call_local", "unreliable_ordered")
func _show_progress(value: float) -> void:
	progress = value


@rpc("any_peer", "call_local", "reliable")
func _struggle() -> void:
	if multiplayer.is_server():
		struggle(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_local", "reliable")
func _stop_drag() -> void:
	if multiplayer.is_server():
		draggers.erase(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_local", "reliable")
func _say_name() -> void:
	var sender := multiplayer.get_remote_sender_id()
	var speaker := _player(sender)
	if not multiplayer.is_server() or speaker == null:
		return
	var why := say_name(speaker)
	if why != "":
		_refused.rpc_id(sender, why)


## The speaker's peer: why the host refused the name.
@rpc("authority", "call_local", "reliable")
func _refused(why: String) -> void:
	hint.text = REFUSALS.get(why, why)
	_refusal_left = refusal_time


func _captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _players() -> Node:
	return get_node_or_null("../../Players")


func _player(peer_id: int) -> Player:
	var players := _players()
	return players.get_node_or_null(str(peer_id)) as Player if players else null


func _anyone_free(except: int) -> bool:
	for player: Player in _players().get_children():
		if player.peer_id() != except and player.state == Player.State.FREE:
			return true
	return false


func _too_far(rescuer: Player, victim: Player) -> bool:
	var chest := victim.global_position + Vector3.UP * (BODY_HEIGHT / 2)
	return rescuer.head.global_position.distance_to(chest) > rescuer.reach + rescuer.reach_slack


## Where the feet go to pin the head under the ceiling above `victim`.
func _ceiling(victim: Player) -> Vector3:
	var from := victim.global_position + Vector3.UP * (BODY_HEIGHT / 2)
	var hit := _ray(victim, from, from + Vector3.UP * 10.0)
	if hit.is_empty():
		return victim.global_position + Vector3.UP * open_rise
	return hit.position - Vector3.UP * (BODY_HEIGHT + ceiling_gap)


## The floor under `at`, or `at` itself when there is none. Props don't count:
## a body never lies on a cabinet or crate.
func _floor(victim: Player, at: Vector3) -> Vector3:
	var from := at + Vector3.UP * (BODY_HEIGHT / 2)
	var hit := _ray(victim, from, from + Vector3.DOWN * 20.0, 1)
	return at if hit.is_empty() else hit.position


## A floor point up to `fling_distance` away in a random direction, short of any wall.
## ponytail: a wall test, not the room graph; a fling through an open doorway can leave the room.
func _fling_point(victim: Player) -> Vector3:
	var angle := rng.randf() * TAU
	var dir := Vector3(cos(angle), 0.0, sin(angle))
	var feet := victim.global_position
	var reach := fling_distance
	# Chest and knee: a window's pane starts at the sill, so one ray can slip under it.
	for height: float in [BODY_HEIGHT / 2, KNEE_HEIGHT]:
		var from := feet + Vector3.UP * height
		var hit := _ray(victim, from, from + dir * fling_distance)
		if not hit.is_empty():
			reach = minf(reach, from.distance_to(hit.position) - 0.4)
	return _floor(victim, feet + dir * maxf(reach, 0.0))


## A ray through the world and, by default, its props, ignoring every player.
func _ray(
	victim: Player, from: Vector3, to: Vector3, mask: int = 1 | Interactable.LAYER
) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	var skip: Array[RID] = []
	for player: Player in _players().get_children():
		skip.append(player.get_rid())
	query.exclude = skip
	return victim.get_world_3d().direct_space_state.intersect_ray(query)
