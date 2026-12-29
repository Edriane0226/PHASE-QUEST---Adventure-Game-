class_name ControlLayout
extends RefCounted
## Where the player has put the touch controls and how big they are (Settings, Edit controls). It belongs to the phone, not
## to an adventure, so it has its own small file and a new game keeps it.
## One entry for each control that was changed: {"at": its middle as a share of the safe screen, "step": its size}.
## A control without an entry stands where world_hud.gd puts it.
const PATH := "user://controls.cfg"
const IDS := [
	"joystick", "fire", "jump", "run", "lens", "thermal", "cryo", "selected", "journal", "guides", "pause",
	"minimap"
]
const NAMES := {
	"joystick": "Joystick",
	"fire": "Fire",
	"jump": "Jump",
	"run": "Run",
	"lens": "Lens",
	"thermal": "Thermal",
	"cryo": "Cryo",
	"selected": "Mode in use",
	"journal": "Journal",
	"guides": "Guides",
	"pause": "Pause",
	"minimap": "Map"
}

## Each step is one size of the drawn dials, so the art stays sharp.
const STEP := 1.15
const SMALLEST := -3
const BIGGEST := 5

static func scale_of(step: int) -> float:
	return pow(STEP, step)

static func normalize(value: Variant) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	for id: String in IDS:
		var entry: Variant = value.get(id)
		if not entry is Dictionary or not entry.get("at") is Vector2 or not entry.at.is_finite():
			continue
		var step: Variant = entry.get("step", 0)
		if not (step is int or step is float) or not is_finite(step):
			continue
		result[id] = {"at": entry.at.clamp(Vector2.ZERO, Vector2.ONE), "step": clampi(int(step), SMALLEST, BIGGEST)}
	return result

static func read() -> Dictionary:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return {}
	return normalize(file.get_value("controls", "layout", {}))

static func write(layout: Dictionary) -> bool:
	var file := ConfigFile.new()
	file.set_value("controls", "layout", normalize(layout))
	return file.save(PATH) == OK
