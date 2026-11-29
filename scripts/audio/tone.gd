## Builds every sound in code as a 16-bit mono AudioStreamWAV. No audio file.
class_name Tone
extends RefCounted

const RATE := 22050


## `seconds` of a sine at `freq` Hz (0 for none) mixed with `noise` (0 to 1) of
## white noise, at `volume`, faded out linearly when `fade` is set. `pad`
## seconds of silence follow, so a looping stream can repeat with a gap.
static func make(
	freq: float, seconds: float, volume := 0.5, noise := 0.0, fade := true, pad := 0.0
) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	var count := int(seconds * RATE)
	samples.resize(count + int(pad * RATE))
	for i in count:
		var t := float(i) / RATE
		var s := sin(TAU * freq * t) * (1.0 - noise) + randf_range(-1.0, 1.0) * noise
		samples[i] = s * volume * ((1.0 - float(i) / count) if fade else 1.0)
	return samples


## Packs samples (-1 to 1) into a stream. A looping stream repeats all of it.
static func stream(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav
