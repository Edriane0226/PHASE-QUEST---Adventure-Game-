class_name ThermalBlastEffects
extends "res://Scripts/World/Effects/device_effect_presentation.gd"
## The Thermal effect: billowing flames, rising embers and a fire at the target. It only shows.

const SHEET = preload("res://assets/pixel_v1/effects/thermal.png")
const START = preload("res://assets/audio/Device/adv07/thermal_start.wav")
const LOOP = preload("res://assets/audio/Device/adv07/thermal_loop.wav")
const RELEASE = preload("res://assets/audio/Device/adv07/thermal_release.wav")

func mode_id() -> String:
	return "thermal"

func sheet() -> Texture2D:
	return SHEET

func audio_clip(phase: String) -> AudioStreamWAV:
	return {"start": START, "loop": LOOP, "release": RELEASE}[phase]
