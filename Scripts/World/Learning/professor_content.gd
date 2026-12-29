class_name ProfessorContent
extends RefCounted
## Finds what the professor should say, from the level and what has been solved in it.

const REGISTRY = preload("res://Scripts/Content/Campaign/world_subregions.gd")
const VISUAL = preload("res://Scripts/UI/Guides/mechanic_visual.gd")
const DISTRICTS = preload("res://Scripts/World/Learning/district_teaching.gd")
const RULES = preload("res://Scripts/Content/Save/phase_transition_rules.gd")
const GARDEN_DEMO = preload("res://Scripts/UI/Support/garden_guide_preview.gd")
const GUIDE_CLIPS = preload("res://Scripts/Content/Learning/guide_clips.gd")

const PHASE_EXPLANATIONS := {
	"freeze_controlled": "The liquid water lost heat and froze into solid ice. It is still water.",
	"evaporate_surface": "Water left the top of the liquid as vapor, a gas you can't see. It had enough heat to leave, but the water did not boil.",
	"boil_volume": "Heat made the water boil. Bubbles of vapor formed all through the liquid.",
	"condense_collect": "Water vapor lost heat and turned into drops of liquid water. The collector caught the water.",
}
const WORLD_REFERENCES := {
	"map": [
		"Map and travel",
		[
			"The gold arrow and the star show where your next task is. Tap the small map to open the full map. Stand at an awake beacon to travel to another awake beacon."
		]
	],
	"task_sidebar": [
		"Current objectives",
		["Your current task is written above your device buttons. Open Pause, then Objectives for the full list."]
	],
	"professor": ["Professor", ["Ask your district Professor for free lessons and puzzle help."]],
	"exit": [
		"District exits",
		["Finish the required tasks, then use the exit. Follow the trail or transit to the next district."]
	],
	"movement": [
		"Moving and running",
		[
			"Use the movement stick to walk. Hold Run to move faster. Walk up to a machine, and its action button appears."
		]
	],
	"crystals": [
		"Collecting crystals",
		[
			"In the Melting Garden, approach a crystal and interact. If frost covers it, stay nearby while it warms, then interact again to collect it."
		]
	],
	"vaporization": [
		"Evaporation and boiling",
		[
			"Liquid water gains energy and becomes invisible water vapor. Evaporation takes place at the surface. Boiling forms vapor bubbles throughout the liquid."
		]
	],
}
static var _cast: Dictionary = {}

static func speaker(subregion: String) -> Dictionary:
	var row := REGISTRY.definition(subregion)
	if row.is_empty():
		return {}
	if _cast.is_empty():
		_cast = JSON.parse_string(
			FileAccess.get_file_as_string("res://assets/characters/professors/r3_v1/cast_registry.json")
		)
	# Zone role comes from preserved zone order, never location/highest completion.
	var zones: Array = ["melting_and_freezing", "vaporization_and_condensation", "heat_and_particles"]
	var role: String = "professor_z%d" % (zones.find(row.zone_id) + 1)
	var actor: Dictionary = _cast.actors.get(role, {})
	return {
		"role": role,
		"character_id": actor.get("character_id", ""),
		"name": actor.get("display_name", ""),
		"portrait": actor.get("portraits", {}).get(role + "_portrait_explaining", ""),
		"subregion": subregion
	}

static func lesson(subregion: String, topic: String, authored: Dictionary = {}) -> Dictionary:
	var result := speaker(subregion)
	if result.is_empty():
		return {}
	var text: Array = WORLD_REFERENCES.get(topic, VISUAL.LESSONS.get(topic, []))
	var local: Variant = authored.get(topic, DISTRICTS.LESSONS.get(subregion, {}).get(topic))
	if local is Dictionary and local.get("title") is String and local.get("paragraphs") is Array:
		text = [local.title, local.paragraphs]
	elif topic == "professor" and not text.is_empty():
		# This retained generic help topic names the local teacher; never mutate legacy copy.
		text = text.duplicate(true)
		text[0] = result.name
	result.merge(
		{
			"topic": topic,
			"available": not text.is_empty(),
			"title": text[0] if not text.is_empty() else topic,
			"paragraphs": text[1] if text.size() > 1 else []
		}
	)
	return result

static func region_for(zone: String, level: int) -> String:
	for row in REGISTRY.definitions():
		if row.zone_id == zone and row.level == level:
			return row.id
	return ""

static func explanation(entry: Dictionary, authored: Dictionary = {}) -> Dictionary:
	var instance: String = str(entry.get("instance_id", ""))
	var region := region_for(instance.get_slice(":", 0), instance.get_slice(":", 1).to_int())
	var result := speaker(region)
	if result.is_empty():
		return {}
	var type_id: String = str(entry.get("type", ""))
	var local: Variant = DISTRICTS.EXPLANATIONS.get(region, {}).get(type_id)
	var text: Variant = authored.get(
		type_id,
		local if local != null else PHASE_EXPLANATIONS.get(type_id, VISUAL.PUZZLE_EXPLANATIONS.get(type_id, ""))
	)
	result.merge(
		{
			"type": type_id,
			"instance_id": instance,
			"text": text if text is String else "",
			"available": text is String and not text.is_empty()
		}
	)
	return result

static func guide(record: Dictionary) -> Dictionary:
	var region := region_for(record.zone, record.level)
	var topic: String = record.topic
	var content := lesson(region, topic)
	var type_id: String = record.get("puzzle_type", "")
	var result := {"title": content.get("title", topic), "speaker": content.get("role", ""),
		"expression": "explaining", "body": "\n\n".join(content.get("paragraphs", [])), "rows": [], "search": false}
	if not type_id.is_empty():
		var outcome := explanation(
			{"type": type_id, "instance_id": "%s:%d:%s" % [record.zone, record.level, record.object]}
		)
		if outcome.get("available", false):
			if not result.body.is_empty():
				result.body += "\n\n"
			result.body += outcome.text
	var processes: Array[String] = []
	for process: String in RULES.PROCESSES:
		var rule: Dictionary = RULES.PROCESSES[process]
		if rule.type == type_id:
			processes.assign([process])
			break
		if rule.capability == topic:
			processes.append(process)
	if not processes.is_empty():
		result.diagram = processes[0]
		result.guide_processes = processes
	return result

## The Guides as the player reads them: one for each lesson of a level, though the save keeps a record for every object
## that taught it. Each has the id of its first record, all its "keys", and in its body every record's explanation once.
## A lesson the game no longer has (an old Zone 3 topic) has nothing to read and is left out.
static func library(records: Dictionary) -> Array:
	var result: Array = []
	var places := {}
	for key: String in records:
		var record: Dictionary = records[key]
		var content := guide(record)
		if str(content.body).strip_edges().is_empty():
			continue
		var region := region_for(record.zone, record.level)
		var lesson_key := "%s:%s" % [region, record.topic]
		if not places.has(lesson_key):
			places[lesson_key] = result.size()
			result.append(
				{
					"id": key,
					"keys": [key],
					"record": record,
					"guide": content,
					"level": REGISTRY.definition(region).get("name", "")
				}
			)
			continue
		var entry: Dictionary = result[places[lesson_key]]
		entry.keys.append(key)
		var known: PackedStringArray = str(entry.guide.body).split("\n\n")
		for paragraph: String in str(content.body).split("\n\n"):
			if not paragraph in known:
				known.append(paragraph)
		entry.guide.body = "\n\n".join(known)
	return result

## The demonstration at the top of a Guide. Every topic a level teaches has a clip (guide_clips.gd); the map lesson keeps
## its own live one, and the help topics only old saves have keep the picture strip of garden_guide_preview.gd.
static func preview(record: Dictionary, reduced := false) -> Control:
	var region := region_for(record.zone, record.level)
	if record.topic in ["map", "checkpoint"] and not region.is_empty():
		var map_demo = preload("res://Scripts/UI/Guides/map_lesson_scenario.gd").new()
		map_demo.mode = "map"
		map_demo.district = region
		return map_demo
	var clip := GUIDE_CLIPS.find(region, record.topic)
	if not clip.is_empty():
		var view: Control = load("res://Scripts/UI/Guides/guide_clip.gd").new()
		view.reduced = reduced
		return view.setup(clip)
	if region == "Z1L1" and GARDEN_DEMO.supports(record.topic):
		var model := GARDEN_DEMO.new()
		model.topic = record.topic
		return model
	return null

static func answer(subregion: String, question: Dictionary, choice: int) -> Dictionary:
	if speaker(subregion).is_empty() or not question.get("choices") is Array or choice < 0 \
			or choice >= question.choices.size() or not question.get("correct") is int:
		return {}
	var feedback: Variant = question.get("feedback", "")
	if feedback is Array:
		feedback = feedback[choice] if choice < feedback.size() else ""
	return {
		"correct": choice == question.correct,
		"feedback": ("Correct. " if choice == question.correct else "Try again. ") + str(feedback),
		"speaker": speaker(subregion)
	}
