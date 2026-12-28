class_name ProceduralAmbient
extends RefCounted

## Sparse procedural music beds for contexts where ShantyDirector is silent.
## Original-work sine pads — no sample assets required.

const MIX_RATE := 22050
const DURATION_SECONDS := 24.0


static func build_stream(mood: StringName) -> AudioStreamWAV:
	var sample_count := roundi(DURATION_SECONDS * MIX_RATE)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var roots: Array[int] = [50, 57, 62]
	var tempo := 0.085
	var minor := false
	var pulse := 0.0
	match mood:
		&"menu":
			roots = [53, 57, 60, 64]
			tempo = 0.06
		&"harbor":
			roots = [50, 55, 59, 62]
			tempo = 0.075
		&"open_sea":
			roots = [45, 52, 57, 64]
			tempo = 0.05
		&"night":
			roots = [48, 51, 55, 58]
			tempo = 0.045
			minor = true
		&"combat":
			roots = [46, 49, 53, 58]
			tempo = 0.14
			minor = true
			pulse = 0.09
		&"combat_high":
			roots = [43, 46, 50, 55, 58]
			tempo = 0.2
			minor = true
			pulse = 0.16
		&"wanted":
			# SA-style heat bed: tense pulse under open world when stars climb.
			roots = [44, 47, 51, 56]
			tempo = 0.12
			minor = true
			pulse = 0.11
		&"crown_harbor":
			roots = [53, 57, 60, 64]
			tempo = 0.068
		&"pirate_harbor":
			roots = [48, 53, 57, 60]
			tempo = 0.09
			minor = true
		&"explore":
			roots = [52, 55, 59, 62]
			tempo = 0.07
		_:
			roots = [50, 57, 62]
	var lead_gain := 0.045
	var drone_gain := 0.012
	if mood == &"combat_high" or mood == &"wanted":
		lead_gain = 0.055
		drone_gain = 0.018
	for sample_index in sample_count:
		var time := float(sample_index) / MIX_RATE
		var breath := 0.55 + 0.45 * sin(time * tempo * TAU)
		var pad := 0.0
		for i in roots.size():
			var midi := int(roots[i])
			if minor and i == 1:
				midi -= 1
			var freq := _midi_frequency(midi)
			var voice := sin(TAU * freq * time) * lead_gain
			voice += sin(TAU * freq * 2.0 * time) * drone_gain
			pad += voice * (0.7 + 0.3 * sin(time * (0.2 + float(i) * 0.07) * TAU))
		var beat_rate := 2.1 if mood == &"combat_high" else (1.4 if pulse > 0.0 else 0.55)
		var beat := fmod(time * beat_rate, 1.0)
		var throb := exp(-beat * 6.0) * pulse * sin(TAU * 62.0 * time)
		if mood == &"combat_high":
			throb += exp(-fmod(time * 4.2, 1.0) * 10.0) * 0.05 * sin(TAU * 88.0 * time)
		var sample := clampf((pad + throb) * breath, -0.85, 0.85)
		pcm.encode_s16(sample_index * 2, roundi(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream


static func _midi_frequency(note: int) -> float:
	return 440.0 * pow(2.0, (float(note) - 69.0) / 12.0)
