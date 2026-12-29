class_name WorldSubregions
extends RefCounted
## The list of the eighteen levels as places in the world: ids, zones and positions. It says where a level is, never
## whether it is open.

const LEVELS = preload("res://Scripts/Content/Campaign/level_registry.gd")

const INDEX = "res://World/Data/subregions.json"
const WORLD_SCENE = "res://World/PhaseWorld.tscn"
const CAMPAIGN_SCENE = "res://World/CampaignWorld.tscn"
const CAMPAIGN_DISTRICTS := {
	"Z1L1": NodePath("GroundSort/Zone1/Garden"),
	"Z1L2": NodePath("GroundSort/Zone1/FrozenMill"),
	"Z1L3": NodePath("GroundSort/Zone1/Stillwater"),
	"Z1L4": NodePath("GroundSort/Zone1/Canal"),
	"Z1L5": NodePath("GroundSort/Zone1/SnowboundWorkshop"),
	"Z1L6": NodePath("GroundSort/Zone1/FrozenDock"),
	"Z2L1": NodePath("GroundSort/Zone2/SunlitLanding"),
	"Z2L2": NodePath("GroundSort/Zone2/DryingOrchard"),
	"Z2L3": NodePath("GroundSort/Zone2/Dewglass"),
	"Z2L4": NodePath("GroundSort/Zone2/ReturningStream"),
	"Z2L5": NodePath("GroundSort/Zone2/SteamworksGarden"),
	"Z2L6": NodePath("GroundSort/Zone2/SkybridgeEngine"),
	"Z3L1": NodePath("GroundSort/Zone3/VanishingIceLab"),
	"Z3L2": NodePath("GroundSort/Zone3/SampleSorting"),
	"Z3L3": NodePath("GroundSort/Zone3/Frostprint"),
	"Z3L4": NodePath("GroundSort/Zone3/ReversibleFrost"),
	"Z3L5": NodePath("GroundSort/Zone3/Observatory"),
	"Z3L6": NodePath("GroundSort/Zone3/PhaseworksCore")
}

# Only reviewed, integrated runtime chunks may be added by later prompts.
const READY_CHUNKS: Dictionary = {}
static var _catalog: Dictionary = {}

## One plain value of a subregion (zone_id, level, completion_key, name), without copying its row. For hot checks that
## read a single field; anything that keeps or changes the row uses definition().
static var _rows: Dictionary = {}

static func _load_index() -> void:
	if not _catalog.is_empty():
		return
	var value = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	if value is Dictionary and value.get("subregions") is Array:
		_catalog = value

## A copy of every level's row.
static func definitions() -> Array:
	_load_index()
	return _catalog.get("subregions", []).duplicate(true)

## The entry with this id, or {} when there is none.
static func definition(id: String) -> Dictionary:
	_load_index()
	# Compare first, copy only the match. Every target and level script asks this many times a frame, so copying each row
	# would be slow.
	for source in _catalog.get("subregions", []):
		if source.id != id:
			continue
		var row: Dictionary = source.duplicate(true)
		row.world_ready = READY_CHUNKS.has(id)
		row.world_scene = READY_CHUNKS.get(id, "")
		return row
	return {}

static func field(id: String, key: String) -> Variant:
	_load_index()
	if _rows.is_empty():
		for source in _catalog.get("subregions", []):
			# the first row with an id wins, as in definition()
			if not _rows.has(source.id):
				_rows[source.id] = source
	var row: Variant = _rows.get(id)
	if not row is Dictionary:
		return null
	var value: Variant = row.get(key)
	assert(not (value is Dictionary or value is Array), "field() returns plain values only")
	return value

static func world_bounds() -> Rect2:
	_load_index()
	var b: Array = _catalog.get("world_bounds", [0, 0, 0, 0])
	return Rect2(b[0], b[1], b[2], b[3])

static func legacy_scene(id: String) -> String:
	var row := definition(id)
	return LEVELS.scene_for_level(str(row.zone_id), int(row.level)) if not row.is_empty() else ""

## Whether a level is ready and the save has unlocked it.
static func can_enter(profile: Node, id: String) -> bool:
	var row := definition(id)
	return not row.is_empty() and row.world_ready and profile.is_level_unlocked(row.zone_id, row.level)

## Whether the level is in the game world and the save has unlocked it.
static func can_enter_campaign(profile: Node, id: String) -> bool:
	if not CAMPAIGN_DISTRICTS.has(id):
		return false
	var zone: Variant = field(id, "zone_id") # Read two fields without copying the row
	var level: Variant = field(id, "level")
	return zone != null and level != null and profile.is_level_unlocked(zone, level)

## A point of the level, as a world point.
static func local_to_ground(id: String, local: Vector2) -> Vector2:
	var row := definition(id)
	return local + Vector2(row.origin[0], row.origin[1]) if not row.is_empty() else Vector2(INF, INF)

## A world point, measured from the level's origin.
static func ground_to_local(id: String, ground: Vector2) -> Vector2:
	return ground - local_to_ground(id, Vector2.ZERO)

## Where a ground point is drawn when it stands this high.
static func projected(ground: Vector2, elevation: float) -> Vector2:
	return ground - Vector2(0, elevation)
