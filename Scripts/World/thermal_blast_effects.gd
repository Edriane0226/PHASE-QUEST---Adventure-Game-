extends "res://Scripts/World/device_effect_presentation.gd"
## Thermal: a flamethrower; puffs billow and rise, embers lift off, a bonfire at the target. Shared lifecycle contains no science progression.
const SHEET = preload("res://assets/pixel_v1/effects/thermal.png")
const START = preload("res://assets/audio/Device/adv07/thermal_start.wav")
const LOOP = preload("res://assets/audio/Device/adv07/thermal_loop.wav")
const RELEASE = preload("res://assets/audio/Device/adv07/thermal_release.wav")
func mode_id() -> String: return "thermal"
func sheet() -> Texture2D: return SHEET
func audio_clip(phase: String) -> AudioStreamWAV: return {"start":START,"loop":LOOP,"release":RELEASE}[phase]
