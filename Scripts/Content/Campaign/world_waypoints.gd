class_name WorldWaypoints
extends RefCounted
## Which level beacons are awake. Additive metadata under data["extras"].
## It never decides entry, credit, stars or checkpoint order, and nothing is earned by it.
const KEY := "world_waypoints"
const VERSION := 1

static func fresh() -> Dictionary:
	return {"version": VERSION, "awake": []}

static func supported(value: Variant) -> bool:
	if value == null:
		return true
	return (value is Dictionary and (value.get("version") is int or value.get("version") is float)
		and value.version == VERSION and value.get("awake") is Array)

static func stored(data: Dictionary) -> Array:
	var value: Variant = data.extras.get(KEY)
	var result: Array = []
	if value == null or not supported(value):
		return result
	for id in value.awake:
		if id is String and not id in result:
			result.append(id)
	return result

## Work done in a level proves that its beacon no longer hides anything.
## A save from before the beacons also counts the level it stands in.
static func earned(data: Dictionary, rules: GDScript) -> Array:
	var result: Array = []
	var raw: Variant = data.extras.get(rules.KEY)
	var world: Dictionary = raw if raw is Dictionary and rules.supported(raw) else {}
	var older: bool = not data.extras.has(KEY)
	var attempts: Variant = world.get("attempts", {})
	var location: Variant = world.get("location", {})
	var run_id: String = rules.region_for_run(data.active_run)
	for row: Dictionary in rules.REGISTRY.definitions():
		var id: String = row.id
		var awake: bool = data.completed.get(row.completion_key, false) is bool and data.completed.get(row.completion_key, false)
		var record: Variant = attempts.get(id, {}) if attempts is Dictionary else {}
		if record is Dictionary:
			awake = awake or _past_start(rules, id, record.get("attempt"), record.get("checkpoint_progress"))
		if run_id == id:
			awake = awake or _past_start(rules, id, data.active_run, null)
		if older:
			awake = awake or (
				location is Dictionary and location.get("subregion") == id
			) or world.get("active_subregion") == id or run_id == id
		if awake:
			result.append(id)
	return result

static func _past_start(rules: GDScript, id: String, attempt: Variant, progress: Variant) -> bool:
	var state: Variant = attempt.get("state", {}) if attempt is Dictionary else {}
	var found: Dictionary = rules.checkpoint_progress(
		id,
		state if state is Dictionary else {},
		progress if progress is Dictionary else {}
	)
	return found.get("unlock_sequence", []).size() > 1

static func with(data: Dictionary, ids: Array) -> Dictionary:
	var value: Variant = data.extras.get(KEY)
	var result: Dictionary = value.duplicate(true) if value is Dictionary else fresh()
	var known := stored(data)
	for id in ids:
		if not id in known:
			known.append(id)
	result.version = VERSION
	result.awake = known
	return result
