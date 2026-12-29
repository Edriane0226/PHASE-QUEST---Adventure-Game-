class_name JournalReplay
extends Control
## Plays what the Journal keeps, for the title menu, where there is no world to do it (world_input.gd plays the same
## things in the game). It records nothing. finished: back to the Journal.

const PANELS := preload("res://UI/Support/SupportPanels.tscn")
const STORY := preload("res://Scripts/Content/Campaign/story.gd")
const HEAT_PARTICLES := preload("res://Scripts/Content/Learning/heat_particles.gd")

signal finished
const FILMS := {
	"prologue": "res://Scripts/UI/Films/intro_film.gd",
	"Z1L6.voyage": "res://Scripts/UI/Films/boat_film.gd",
	"Z2L6.ride": "res://Scripts/UI/Films/lift_film.gd",
	"crossing.vale": "res://Scripts/UI/Films/boat_film.gd",
	"crossing.dock": "res://Scripts/UI/Films/boat_film.gd",
	"crossing.lab": "res://Scripts/UI/Films/lift_film.gd",
	"crossing.engine": "res://Scripts/UI/Films/lift_film.gd",
	"Z3L6.ending": "res://Scripts/UI/Films/ending_film.gd"
}
var profile: Node
var reduced := false
var shown: Control
var lines: Array = []
var page := 0
var story_id := ""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

## action and value as the Journal's entries name them: replay_story, replay_demo or replay_heat_particles.
func play(action: String, value: String, from: Node) -> bool:
	profile = from
	reduced = profile.data.extras.get("level1_reduced_effects", false) == true
	match action:
		"replay_story":
			return _story(value.trim_prefix("story_"))
		"replay_demo":
			var demo := _open("res://Scripts/UI/Guides/demonstration_panel.gd")
			demo.finished.connect(func(_id: String, _action: String): stop())
			return demo.present(value.trim_prefix("demo_"), reduced, true)
		"replay_heat_particles":
			return _made(value.trim_prefix("hp_"))
	return false

func _open(path: String) -> Control:
	shown = load(path).new()
	shown.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shown)
	return shown

func _made(id: String) -> bool:
	var saved: Dictionary = HEAT_PARTICLES.record(profile.data.extras)
	if id == "diagram":
		_open("res://Scripts/UI/Science/diagram_board.gd").closed.connect(stop)
		shown.present(saved.diagram, true, "Your diagram")
		return true
	if id.begins_with("flowchart_"):
		var chart := id.trim_prefix("flowchart_")
		_open("res://Scripts/UI/Science/flowchart_builder.gd").closed.connect(stop)
		return shown.present(chart, saved.flowcharts.get(chart, []), true)
	var key := id.trim_prefix("look_")
	_open("res://Scripts/UI/Science/particle_view.gd").closed.connect(stop)
	return shown.present(
		{"title": "Lens", "change": key} if HEAT_PARTICLES.CHANGES.has(key) else {"title": "Lens", "state": key},
		reduced,
		true
	)

func _story(id: String) -> bool:
	story_id = id
	page = 0
	lines = STORY.lines_for(id, profile.data, str(profile.data.get("player_name", "Explorer")))
	if lines.is_empty():
		return false
	if FILMS.has(id):
		_open(FILMS[id]).turned.connect(_next)
		if id != "prologue":
			shown.story_id = id
	else:
		shown = PANELS.instantiate()
		shown.set_anchors_preset(PRESET_FULL_RECT)
		add_child(shown)
		shown.intent_requested.connect(
			func(_panel: String, action: String, _payload: Dictionary): if action == "story_next": _next()
		)
	_show_line()
	return true

func _show_line() -> void:
	var line: Array = lines[page]
	if FILMS.has(story_id):
		shown.show_page(page, str(line[1]), lines.size(), reduced, true)
		return
	shown.open_panel(
		"guides.library",
		{
			"title": str(STORY.scene(story_id, profile.data).get("title", "")),
			"speaker": str(line[0]),
			"expression": str(line[2]) if line.size() > 2 else "neutral",
			"body": str(line[1]),
			"dialogue": true,
			"search": false,
			"rows": [],
			"reduced": reduced,
			"actions": [{"id": "story_next", "label": "Continue", "enabled": true, "tap": true}]
		}
	)

func _next() -> void:
	page += 1
	if page >= lines.size():
		stop()
	else:
		_show_line()

## Ends it, also when the phone's Back is used.
func stop() -> void:
	if not is_instance_valid(shown):
		return
	if shown.has_method("close"):
		shown.close()
	shown.hide()
	shown.queue_free()
	shown = null
	lines = []
	finished.emit()
