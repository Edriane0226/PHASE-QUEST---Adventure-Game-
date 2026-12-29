class_name SoundSynth
extends RefCounted
## Makes the game's simple sounds from mathematics, with no sound file. It only makes streams; audio_manager.gd plays
## them. Every random generator has a fixed seed, so a sound is the same each time.

const RATE := 22050

## A row of short notes, each beat seconds long.
static func sequence(notes: Array, beat: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(notes.size() * beat * RATE) * 2)
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		var local := fmod(t, beat)
		var frequency := float(notes[mini(int(t / beat), notes.size() - 1)])
		var envelope := minf(local / 0.008, 1.0) * pow(1.0 - local / beat, 2)
		var sample := (sin(TAU * frequency * t) + 0.18 * sin(TAU * frequency * 2 * t)) * envelope * 0.55
		data.encode_s16(i * 2, int(clampf(sample, -1, 1) * 32767))
	return _wav(data, false)

## One struck bell.
static func bell(frequency: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(0.72 * RATE) * 2)
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		var phase := TAU * frequency * t
		var partials := sin(phase) * exp(-6.0 * t) + 0.38 * sin(phase * 2.41) * exp(-11.0 * t)
		var envelope := minf(t / 0.004, 1.0) * minf((0.72 - t) / 0.035, 1.0)
		data.encode_s16(i * 2, int(partials * envelope * 18000.0))
	return _wav(data, false)

## A sound of change: "thaw", "melting", "melt_finish", "heater" or "vent".
static func texture(cue: String) -> AudioStreamWAV:
	var duration := 2.0 if cue in ["thaw", "melting"] else 0.65
	var data := PackedByteArray()
	data.resize(int(duration * RATE) * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8427
	var filtered := 0.0
	var crackle := 0.0
	var drip := 0.0
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		filtered = lerpf(filtered, noise, 0.12)
		var edge := minf(t / 0.04, 1.0) * minf((duration - t) / 0.08, 1.0)
		var sample := 0.0
		match cue:
			"thaw":
				var sparkle := pow(maxf(0.0, sin(TAU * 4.0 * t)), 12.0)
				sample = filtered * 0.35 + sin(TAU * 1320.0 * t) * sparkle * 0.13 + noise * 0.07
			"melting", "melt_finish":
				# Irregular ice fractures and soft wet drips, without pitched sweeps.
				if rng.randf() < 0.00016:
					crackle = rng.randf_range(0.15, 0.45)
				if rng.randf() < 0.00012:
					drip = rng.randf_range(0.25, 0.65)
				crackle *= 0.98
				drip *= 0.997
				sample = filtered * 0.14 + (noise - filtered) * crackle + filtered * drip * 1.6
				if cue == "melt_finish":
					sample *= exp(-t * 4.0)
			"heater":
				sample = (
					filtered * 1.5 + noise * 0.18
				) * sin(PI * t / duration) + sin(TAU * 75.0 * t) * exp(-t * 8.0) * 0.25
			"vent":
				sample = filtered * sin(PI * t / duration) * 0.9 + sin(TAU * 180.0 * t) * exp(-fmod(t, 0.12) * 65.0) * 0.17
		data.encode_s16(i * 2, int(clampf(sample * edge, -1.0, 1.0) * 32767))
	return _wav(data, cue in ["thaw", "melting"])

## One footstep on snow or cement. variant changes the grain, so steps do not sound alike.
static func footstep(surface: String, variant: int) -> AudioStreamWAV:
	var duration := 0.24 if surface == "snow" else 0.10
	var data := PackedByteArray()
	data.resize(int(duration * RATE) * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1607 + variant * 379
	var low := 0.0
	var soft := 0.0
	var grain := 0.0
	var grain_remaining := 0
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.16)
		soft = lerpf(soft, noise, 0.045)
		var attack := minf(t / (0.003 if surface == "cement" else 0.012), 1.0)
		var sample := 0.0
		match surface:
			"snow":
				# Irregular compressed-snow grains, without pitched or periodic tones.
				if grain_remaining <= 0:
					grain = rng.randf_range(0.18, 1.0)
					grain_remaining = rng.randi_range(90, 360)
				grain_remaining -= 1
				var crunch := (noise - low) * 0.16 + low * 0.8
				sample = crunch * grain * exp(-t * 15.0) + soft * 1.1 * exp(-t * 32.0)
			"cement":
				# Short, firm heel tap with a little grit.
				sample = sin(TAU * 145.0 * t) * exp(-t * 65.0) * 0.55 + noise * exp(-t * 100.0) * 0.38
		var fade := minf((duration - t) / 0.02, 1.0)
		data.encode_s16(i * 2, int(clampf(sample * attack * fade, -1, 1) * 32767))
	return _wav(data, false)

## A steam whistle: a breathy two-tone shriek that rises and falls.
static func whistle() -> AudioStreamWAV:
	var duration := 1.8
	var data := PackedByteArray()
	data.resize(int(duration * RATE) * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6113
	var air := 0.0
	var phase_a := 0.0
	var phase_b := 0.0
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.3)
		var swell := minf(t / 0.25, 1.0) * minf((duration - t) / 0.35, 1.0)
		var pitch := 1650.0 + 120.0 * minf(t / 0.4, 1.0) + 18.0 * sin(TAU * 6.0 * t)
		phase_a += TAU * pitch / RATE
		phase_b += TAU * pitch * 1.26 / RATE
		var sample := (sin(phase_a) * 0.32 + sin(phase_b) * 0.18 + air * 0.22) * swell
		data.encode_s16(i * 2, int(clampf(sample * 0.7, -1.0, 1.0) * 32767))
	return _wav(data, false)

## A running sound without a seam: "water_run", "wind" or "wheel_turn".
static func loop(kind: String) -> AudioStreamWAV:
	var duration := 2.4 if kind == "water_run" else 2.2
	var data := PackedByteArray()
	data.resize(int(duration * RATE) * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417 if kind == "water_run" else (5531 if kind == "wind" else 9183)
	var low := 0.0
	var mid := 0.0
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.05)
		mid = lerpf(mid, noise, 0.22)
		var sample := 0.0
		if kind == "wind":
			# Z2L2: a soft wind over the orchard's crest, breathy, in two slow gusts a loop (no seam).
			var gust := 0.55 + 0.45 * sin(TAU * t / duration * 2.0 - PI / 2.0) * 0.5 + 0.225
			sample = (low * 0.9 + (mid - low) * 0.12) * gust * 0.6
		elif kind == "water_run":
			# A steady rush with a slow swell; whole cycles of the swell, so the loop has no seam.
			var swell := 0.75 + 0.25 * sin(TAU * t / duration * 2.0)
			sample = (low * 1.1 + (mid - low) * 0.35) * swell
		else:
			# Four paddles a loop: each one a soft knock and a splash, with the axle's low creak under it.
			var beat := fmod(t, duration / 4.0)
			sample = sin(TAU * 62.0 * t) * exp(-beat * 18.0) * 0.45 + mid * exp(-beat * 6.0) * 0.5 + low * 0.25
			sample += sin(TAU * (140.0 + 18.0 * sin(TAU * t / duration)) * t) * 0.03
		data.encode_s16(i * 2, int(clampf(sample * 0.8, -1.0, 1.0) * 32767))
	return _wav(data, true)

## Wraps raw 16-bit samples in a stream.
static func _wav(data: PackedByteArray, looped: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = data.size() / 2 - 1
	return stream
