## The Occupant's drone: a low beating hum synthesised here, no file. It gets
## louder and higher as the Occupant's room gets nearer the listener's, in doors.
class_name Drone
extends AudioStreamPlayer

const RATE := 22050
## Loop length. Every frequency below makes whole cycles in it, so the loop is seamless.
const SECONDS := 4.0
## [hz, amplitude]: a low fundamental, a near-unison partner that beats against it,
## a fifth above, and harmonics small speakers can play.
const PARTIALS := [
	[55.0, 0.45],
	[55.5, 0.35],
	[82.5, 0.2],
	[110.25, 0.08],
	[110.0, 0.25],
	[165.0, 0.12],
	[220.0, 0.06]
]
## The partials' summed amplitude, so the peak never clips.
const HEADROOM := 1.55
## Slow swell, in hz (one per loop).
const SWELL := 0.25

## Volume with the Occupant in the listener's room.
@export var near_db := -4.0
## Doors away at which it falls silent.
@export var reach := 5
@export var far_pitch := 0.85
@export var near_pitch := 1.1


func _ready() -> void:
	bus = &"Drone"
	stream = make_stream()
	set_distance(-1)


## A seamless looping hum, built sample by sample.
static func make_stream() -> AudioStreamWAV:
	var frames := int(RATE * SECONDS)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / RATE
		var v := 0.0
		for p: Array in PARTIALS:
			v += p[1] * sin(TAU * p[0] * t)
		v *= (0.7 + 0.3 * sin(TAU * SWELL * t)) / HEADROOM
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = frames
	return wav


## 1 with the Occupant in the room, falling to 0 at `reach` doors; 0 when
## `doors` is -1 (no Occupant, or no path).
func closeness(doors: int) -> float:
	return 0.0 if doors < 0 else clampf(1.0 - float(doors) / reach, 0.0, 1.0)


## Sets the level from the doors between the listener and the Occupant.
func set_distance(doors: int) -> void:
	var near := closeness(doors)
	if near <= 0.0:
		volume_db = -80.0
		if playing:
			stop()
		return
	volume_db = near_db + linear_to_db(near)
	pitch_scale = lerpf(far_pitch, near_pitch, near)
	if not playing and is_inside_tree():
		play()
