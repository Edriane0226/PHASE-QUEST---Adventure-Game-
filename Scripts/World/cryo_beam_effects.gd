extends "res://Scripts/World/device_effect_presentation.gd"
## Cryo: a frost spray with falling snow and ice spikes along the ground; ice crystals grow at the target only on qualified contact.
const SHEET = preload("res://assets/pixel_v1/effects/cryo.png")
const START = preload("res://assets/audio/Device/adv07/cryo_start.wav")
const LOOP = preload("res://assets/audio/Device/adv07/cryo_loop.wav")
const RELEASE = preload("res://assets/audio/Device/adv07/cryo_release.wav")
func mode_id() -> String: return "cryo"
func sheet() -> Texture2D: return SHEET
func audio_clip(phase: String) -> AudioStreamWAV: return {"start":START,"loop":LOOP,"release":RELEASE}[phase]
