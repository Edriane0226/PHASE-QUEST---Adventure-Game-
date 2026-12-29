class_name CryoBeamEffects
extends "res://Scripts/World/Effects/device_effect_presentation.gd"
## The Cryo effect: a spray of frost with snow and ice spikes. Ice grows on the target only when the shot really works
## on it.

const SHEET = preload("res://assets/pixel_v1/effects/cryo.png")
const START = preload("res://assets/audio/Device/adv07/cryo_start.wav")
const LOOP = preload("res://assets/audio/Device/adv07/cryo_loop.wav")
const RELEASE = preload("res://assets/audio/Device/adv07/cryo_release.wav")

func mode_id() -> String:
	return "cryo"

func sheet() -> Texture2D:
	return SHEET

func audio_clip(phase: String) -> AudioStreamWAV:
	return {"start": START, "loop": LOOP, "release": RELEASE}[phase]
