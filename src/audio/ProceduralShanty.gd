class_name ProceduralShanty
extends RefCounted

const MIX_RATE := 22050
const DURATION_SECONDS := 18.0
const TRUTH_MELODY: Array[int] = [62, 65, 69, 67, 65, 62, 57, 60, 62, 65, 67, 69, 72, 69, 67, 65, 62, 65, 69, 67, 65, 62, 60, 57, 60, 62, 65, 69, 67, 65, 62, 57]
const MYTH_MELODY: Array[int] = [62, 65, 67, 70, 69, 65, 62, 58, 62, 65, 69, 70, 74, 70, 69, 65, 62, 60, 58, 57, 62, 65, 67, 69, 70, 69, 65, 62, 58, 60, 62, 57]
const DECK_MELODY: Array[int] = [57, 60, 62, 65, 62, 60, 57, 55, 57, 60, 62, 65, 69, 65, 62, 60, 57, 60, 62, 65, 62, 57, 55, 53, 55, 57, 60, 62, 65, 62, 60, 57]


static func get_arrangement(version: StringName) -> Dictionary:
	if version == &"myth":
		return {"tempo": 122.0, "melody": MYTH_MELODY.duplicate(), "minor": true}
	if version == &"deck":
		return {"tempo": 114.0, "melody": DECK_MELODY.duplicate(), "minor": false}
	return {"tempo": 108.0, "melody": TRUTH_MELODY.duplicate(), "minor": false}


## energy: &"muted" (mutiny — no play), &"normal", &"high_loyalty" (hum/clap layers)
static func resolve_energy(average_loyalty: int, mutiny_pending: bool, crew_count: int) -> StringName:
	if mutiny_pending or crew_count <= 0:
		return &"muted"
	if average_loyalty >= 55 and crew_count >= 2:
		return &"high_loyalty"
	return &"normal"


static func build_stream(version: StringName, energy: StringName = &"normal") -> AudioStreamWAV:
	if energy == &"muted":
		return null
	var arrangement := get_arrangement(version)
	var melody := arrangement.melody as Array
	var beat_seconds := 60.0 / float(arrangement.tempo)
	var sample_count := roundi(DURATION_SECONDS * MIX_RATE)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var chord: Array[int] = []
	chord.assign([50, 57, 62] if not bool(arrangement.minor) else [50, 57, 60])
	# Its own generator: this runs on a worker thread.
	var noise := RandomNumberGenerator.new()
	var loyalty_boost := 1.0 if energy == &"high_loyalty" else 0.0
	for sample_index in sample_count:
		var time := float(sample_index) / MIX_RATE
		var beat := time / beat_seconds
		var note_index := int(floor(beat)) % melody.size()
		var note_phase := fmod(beat, 1.0)
		var frequency := _midi_frequency(int(melody[note_index]))
		# Short harmonic-rich plucks mimic a concertina/mandolin lead.
		var envelope := exp(-note_phase * 3.1) * minf(note_phase * 18.0, 1.0)
		var lead := (sin(TAU * frequency * time) + sin(TAU * frequency * 2.0 * time) * 0.28) * envelope * 0.34
		# A quiet three-note drone keeps the tune tavern-like rather than a bare
		# test oscillator. The second verse shifts mode after the bard's choice.
		var drone := 0.0
		for midi_note in chord:
			drone += sin(TAU * _midi_frequency(midi_note) * time) * 0.035
		var beat_pulse := exp(-fmod(beat, 1.0) * 9.0)
		var stomp := sin(TAU * (72.0 - minf(fmod(beat, 1.0) * 32.0, 35.0)) * time) * beat_pulse * 0.11
		# High loyalty: crew hum (soft mid drone) + clap layer on the beat.
		var hum := 0.0
		var clap := 0.0
		if loyalty_boost > 0.0:
			hum = sin(TAU * _midi_frequency(53) * time) * 0.04 * (0.55 + 0.45 * sin(beat * 0.5))
			var clap_env := exp(-fmod(beat * 2.0, 1.0) * 22.0)
			clap = noise.randf_range(-1.0, 1.0) * clap_env * 0.09
		var sample := clampf(lead + drone + stomp + hum + clap, -0.92, 0.92)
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
