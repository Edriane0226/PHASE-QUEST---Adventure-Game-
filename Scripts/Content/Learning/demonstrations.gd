class_name Demonstrations
extends RefCounted
## First-use demonstrations. The catalog of short clips, which context or mode starts each one, and the save record of
## what the player has seen. It grants nothing: no progress, state, star or unlock.
##
## The record lives in extras.demonstrations_seen as {"version":1,"seen":{id:true}}. An old save counts a
## demonstration as seen once any level that introduces it is complete, so returning players are not stopped for
## things they already did.
##
## A clip is drawn by Scripts/UI/Guides/demonstration_panel.gd from exported pixel sheets:
##   size    the stage in art pixels; the panel draws it at a whole-number scale
##   length  seconds before the loop starts again
##   still   the moment shown under Reduced Effects
##   layers  each plays a sheet ("folder/group" under assets/pixel_v1) through a list of [clip, seconds] steps at
##           "at" (the sheet's pivot). Seconds 0 means the clip's own length. "path" moves it ([seconds, x, y]),
##           "show" limits when it is drawn ([from, to] seconds).
##   beams   the device beam: {mode, from, to, start, end}
##   stick   where the Fire stick is drawn: it is pushed toward the beam, first inside its ring (looking),
##           then past it while the beam runs (firing)
## A level adds one entry for each new object it brings.
const SAVE_KEY := "demonstrations_seen"
const VERSION := 1
const ZONES := ["melting_and_freezing", "vaporization_and_condensation", "heat_and_particles"]

const CATALOG := {
	# ------------------------------------------------------------------ device modes
	"mode_thermal": {"kind": "mode", "title": "Thermal", "line": "Push the Fire stick past its ring to fire. Thermal puts heat in: warm ice melts into water.", "introduced": ["Z1L1"],
		"clip": {"size": [176, 112], "stick": [156, 20], "length": 5.0, "still": 3.4,
			"layers": [{"sheet": "zone_1/barrier_direct", "at": [124, 134], "steps": [["idle_solid", 1.0], ["to_melting_early_from_solid", 0], ["idle_melting_early", 0.6], ["to_melting_late_from_melting_early", 0], ["idle_melting_late", 0.6], ["to_liquid_from_melting_late", 0], ["idle_liquid", 5.0]]},
				{"sheet": "cast/explorer", "at": [30, 100], "steps": [["idle_east", 0.24], ["aim_east", 0.36], ["fire_east", 2.6], ["idle_east", 5.0]]}],
			"beams": [{"mode": "thermal", "from": [47, 76], "to": [100, 74], "start": 0.6, "end": 3.2}]}},
	"mode_cryo": {"kind": "mode", "title": "Cryo", "line": "Push the Fire stick past its ring to fire. Cryo takes heat out: water freezes into ice.", "introduced": ["Z1L3"],
		"clip": {"size": [176, 112], "stick": [156, 20], "length": 5.0, "still": 3.6,
			"layers": [{"sheet": "demos/cup", "at": [116, 100], "steps": [["idle_liquid", 1.0], ["to_frozen_from_liquid", 0], ["idle_frozen", 5.0]]},
				{"sheet": "cast/explorer", "at": [30, 100], "steps": [["idle_east", 0.24], ["aim_east", 0.36], ["fire_east", 2.4], ["idle_east", 5.0]]}],
			"beams": [{"mode": "cryo", "from": [47, 76], "to": [104, 80], "start": 0.6, "end": 3.0}]}},
	# Lens never fires: a dotted sight line, no beam.
	"mode_lens": {"kind": "mode", "title": "Lens", "line": "Push the Fire stick to look through the Lens. It heats and cools nothing, but it opens every puzzle in the Laboratory.", "introduced": ["Z3L1"],
		"clip": {"size": [176, 112], "stick": [156, 20], "length": 5.0, "still": 3.0,
			"layers": [{"sheet": "zone_1/barrier_direct", "at": [124, 134], "steps": [["idle_solid", 5.0]]},
				{"sheet": "cast/explorer", "at": [30, 100], "steps": [["idle_east", 0.44], ["aim_east", 0.36], ["fire_east", 2.2], ["idle_east", 5.0]]}],
			"beams": [{"mode": "lens", "from": [47, 76], "to": [100, 74], "start": 0.8, "end": 3.0}]}},
	# ------------------------------------------------------------------ mechanics
	"carry": {"kind": "mechanic", "title": "Carrying", "line": "Pick a thing up, then take it where it is needed. No running or jumping while you carry.", "introduced": ["Z1L1"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.6,
			"layers": [{"sheet": "cast/explorer", "at": [40, 100], "steps": [["walk_east", 1.4], ["lift_east", 0.6], ["carry_walk_east", 3.0]], "path": [[0.0, 40, 100], [1.4, 88, 100], [2.0, 88, 100], [5.0, 150, 100]]},
				{"sheet": "zone_1/fuel_bundle", "at": [96, 104], "steps": [["idle_pickup", 1.4], ["carry", 3.6]], "path": [[0.0, 96, 104], [1.4, 96, 104], [1.525, 96, 87], [1.65, 94, 78], [1.775, 92, 64], [1.9, 89, 56], [2.0, 89, 56], [5.0, 151, 56]]}]}},
	"fall": {"kind": "mechanic", "title": "If you fall", "line": "A fall is never the end. You start again at the last lit stone.", "introduced": ["Z1L1"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 4.2,
			"layers": [{"sheet": "world/checkpoint_stone", "at": [136, 104], "steps": [["idle_lit", 5.0]]},
				{"sheet": "cast/explorer", "at": [24, 84], "steps": [["walk_east", 1.2], ["idle_east", 3.8]], "path": [[0.0, 24, 84], [1.2, 58, 84], [1.8, 58, 124], [3.0, 112, 100], [5.0, 112, 100]], "show": [[0.0, 1.8], [3.0, 5.0]]}]}},
	# ------------------------------------------------------------------ Level 1, the Melting Garden
	"brazier": {"kind": "object", "title": "Fire bowl", "line": "Put dry wood in the bowl. Fire puts heat into what is near it.", "introduced": ["Z1L1"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.8,
			"layers": [{"sheet": "zone_1/heater", "at": [88, 104], "steps": [["idle_empty", 1.2], ["to_fueled_from_empty", 0], ["idle_fueled", 0.8], ["to_active_from_fueled", 0], ["idle_active", 5.0]]}]}},
	"fan": {"kind": "object", "title": "Fan", "line": "With its blades fitted, the fan pushes air along. Air from a fire carries its heat.", "introduced": ["Z1L1"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.5,
			"layers": [{"sheet": "zone_1/fan", "at": [88, 104], "steps": [["idle_off", 1.4], ["to_turn_from_off", 0], ["idle_turn", 5.0]]}]}},
	"mirror": {"kind": "object", "title": "Mirror", "line": "Turn the mirror to send the lamp's light where you point it.", "introduced": ["Z1L1"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 2.0,
			"layers": [{"sheet": "zone_1/mirror", "at": [88, 104], "steps": [["idle_orientation_0", 1.0], ["to_orientation_1_from_orientation_0", 0], ["idle_orientation_1", 1.0], ["to_orientation_2_from_orientation_1", 0], ["idle_orientation_2", 5.0]]}]}},
	"crystal": {"kind": "object", "title": "Frost crystal", "line": "Warm the frost off a crystal, then pick it up.", "introduced": ["Z1L1"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.6,
			"layers": [{"sheet": "zone_1/crystal0", "at": [88, 104], "steps": [["idle_locked", 1.0], ["to_warming_from_locked", 0], ["idle_warming", 0.8], ["to_ready_from_warming", 0], ["idle_ready", 5.0]]}]}},
	# ------------------------------------------------------------------ Level 2, the Frozen Mill
	"bell": {"kind": "object", "title": "Bell", "line": "Each bell rings its own note. Listen to it.", "introduced": ["Z1L2"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 1.6,
			"layers": [{"sheet": "zone_1/bell_mid", "at": [91, 89], "steps": [["idle_idle", 1.0], ["use", 0], ["idle_played", 1.4], ["to_idle_from_played", 0], ["idle_idle", 5.0]]}]}},
	# ------------------------------------------------------------------ Level 3, Stillwater Crossing
	"dam_gate": {"kind": "object", "title": "Dam gate", "line": "A dam gate holds water back.", "introduced": ["Z1L3"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 4.0,
			"layers": [{"sheet": "demos/dam_stream", "at": [88, 104], "steps": [["idle_flowing", 1.6], ["to_still_from_flowing", 0], ["idle_still", 5.0]]}]}},
	# ------------------------------------------------------------------ Level 4, the Two-State Canal
	"sluice_board": {"kind": "object", "title": "Sluice board", "line": "The board keeps water out of a channel.", "introduced": ["Z1L4"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 4.0,
			"layers": [{"sheet": "demos/sluice", "at": [88, 60], "steps": [["idle_flowing", 1.6], ["to_still_from_flowing", 0], ["idle_still", 5.0]]}]}},
	"sluice_crank": {"kind": "object", "title": "Sluice crank", "line": "Turn the crank to lift the sluice gate and let water through.", "introduced": ["Z1L2"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.6,
			"layers": [{"sheet": "demos/mill_crank", "at": [32, 104], "steps": [["idle_locked", 1.0], ["use", 0], ["idle_turned", 5.0]]},
				{"sheet": "world/mill_sluice", "at": [116, 104], "steps": [["idle_thawed", 1.6], ["to_raised_from_thawed", 0], ["idle_raised", 5.0]]}]}},
	# ------------------------------------------------------------------ Zone 2 Level 1, the Sunlit Landing
	"hand_pump": {"kind": "object", "title": "Hand pump", "line": "Pump the lever to get water.", "introduced": ["Z2L1"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.4,
			"layers": [{"sheet": "zone_2/landing_pump", "at": [66, 92], "steps": [["idle_idle", 0.8], ["idle_pumping", 2.0], ["idle_idle", 5.0]]},
				{"sheet": "zone_2/landing_kettle", "at": [96, 104], "steps": [["idle_empty", 0.8], ["idle_filling", 2.0], ["idle_full", 5.0]]}]}},
	"fire_pit": {"kind": "object", "title": "Fire pit", "line": "Fire puts heat into what sits on it.", "introduced": ["Z2L1"],
		"clip": {"size": [176, 112], "stick": [156, 20], "length": 6.0, "still": 4.4,
			"layers": [{"sheet": "zone_2/landing_fire", "at": [112, 96], "steps": [["idle_cold", 1.6], ["to_burning_from_cold", 0], ["idle_burning", 6.0]]},
				{"sheet": "zone_2/landing_kettle", "at": [112, 78], "steps": [["idle_full", 2.8], ["idle_warm", 6.0]]},
				{"sheet": "cast/explorer", "at": [30, 100], "steps": [["idle_east", 6.0]]}],
			"beams": [{"mode": "thermal", "from": [44, 78], "to": [104, 94], "start": 0.4, "end": 1.8}]}},
	# ------------------------------------------------------------------ Zone 2 Level 2, the Drying Orchard
	"clothes_line": {"kind": "object", "title": "Clothes line", "line": "Water leaves wet things as they dry.", "introduced": ["Z2L2"],
		"clip": {"size": [176, 112], "length": 6.0, "still": 4.6,
			"layers": [{"sheet": "zone_2/orchard_line", "at": [88, 92], "steps": [["idle_wet_wind", 1.4], ["idle_wet2_wind", 0.9], ["idle_damp_wind", 0.9], ["idle_damp2_wind", 0.9], ["idle_dry_wind", 6.0]]}]}},
	# ------------------------------------------------------------------ Zone 2 Level 3, the Dewglass Greenhouse
	"cold_glass": {"kind": "object", "title": "Cold glass", "line": "Water from the air collects on cold things.", "introduced": ["Z2L3"],
		"clip": {"size": [176, 112], "length": 6.0, "still": 4.6,
			"layers": [{"sheet": "zone_2/ice_glass", "at": [88, 96], "steps": [["idle_dry", 1.6], ["idle_misted", 1.6], ["idle_beaded", 6.0]]}]}},
	# ------------------------------------------------------------------ Zone 2 Level 4, the Returning Stream
	"spring_tap": {"kind": "object", "title": "Spring tap", "line": "Running cold water keeps the glass cool.", "introduced": ["Z2L4"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.6,
			"layers": [{"sheet": "zone_2/cold_slab", "at": [96, 100], "steps": [["idle_dry", 1.6], ["idle_running", 5.0]]},
				{"sheet": "zone_2/spring_tap", "at": [54, 84], "steps": [["idle_off", 1.4], ["idle_on", 5.0]]}]}},
	# ------------------------------------------------------------------ Zone 2 Level 5, the Steamworks Garden
	"cold_coil": {"kind": "object", "title": "Cold coil", "line": "Cold turns steam back into water.", "introduced": ["Z2L5"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.6,
			"layers": [{"sheet": "zone_2/coil_pot", "at": [88, 88], "steps": [["idle_cold", 1.4], ["idle_steaming", 5.0]]}]}},
	# ------------------------------------------------------------------ Zone 2 Level 6, the Skybridge Engine
	"cold_cap": {"kind": "object", "title": "Cold cap", "line": "Snow in the cap keeps the top of the tower cold.", "introduced": ["Z2L6"],
		"clip": {"size": [176, 112], "length": 5.0, "still": 3.6,
			"layers": [{"sheet": "zone_2/cold_cap", "at": [88, 80], "steps": [["idle_warm", 1.6], ["idle_basket", 5.0]]}]}},
	# The id frost_thermometer is retired. A save that saw it keeps the id; nothing reads it.
}

## Which demonstration a context key ("Z1L1:mirror2") starts. Ids that differ only by a trailing number share one.
const OBJECTS := {
	"Z1L1": {"brazier": "brazier", "vent": "fan", "mirror": "mirror", "crystal": "crystal"},
	"Z1L3": {"wheel": "dam_gate"},
	"Z1L4": {"board": "sluice_board"},
	"Z1L2": {"MillDock": "bell", "HeatRouteStation": "bell", "HeaterCartridge": "bell", "CrankSocket": "sluice_crank"},
	"Z2L1": {"pump": "hand_pump", "fire": "fire_pit"},
	"Z2L2": {"line_crest": "clothes_line", "line_still": "clothes_line", "line_shade": "clothes_line"},
	"Z2L3": {"pane": "cold_glass"},
	"Z2L4": {"tap": "spring_tap"},
	"Z2L5": {"valve": "cold_coil"},
	"Z2L6": {"hoist": "cold_cap"},
}

static func for_context(key: String) -> String:
	var level := key.get_slice(":", 0)
	var id := key.get_slice(":", 1)
	var table: Dictionary = OBJECTS.get(level, {})
	if table.has(id):
		return table[id]
	var plain := id
	while not plain.is_empty() and plain.right(1).is_valid_int():
		plain = plain.left(-1)
	return table.get(plain, "")

static func for_mode(mode: String) -> String:
	var id := "mode_" + mode
	return id if CATALOG.has(id) else ""

## The entry with this id, or {} when there is none.
static func definition(id: String) -> Dictionary:
	return CATALOG.get(id, {})

## The record, or an empty one. A newer version is kept as it is and read as empty.
static func record(extras: Dictionary) -> Dictionary:
	var raw: Variant = extras.get(SAVE_KEY)
	if raw is Dictionary and raw.get("version") == VERSION and raw.get("seen") is Dictionary:
		return raw
	return {"version": VERSION, "seen": {}}

static func supported(extras: Dictionary) -> bool:
	var raw: Variant = extras.get(SAVE_KEY)
	return raw == null or (raw is Dictionary and raw.get("version") == VERSION)

static func _level_done(completed: Dictionary, region: String) -> bool:
	var zone := int(region.substr(1, 1)) - 1
	if zone < 0 or zone >= ZONES.size():
		return false
	var value: Variant = completed.get("%s:%d" % [ZONES[zone], int(region.substr(3))], false)
	return value is bool and value

## Seen in this save, or introduced by a level this save has already finished.
static func seen(data: Dictionary, id: String) -> bool:
	var extras: Dictionary = data.get("extras", {})
	if record(extras).seen.get(id, false) == true:
		return true
	var completed: Dictionary = data.get("completed", {})
	for region: String in definition(id).get("introduced", []):
		if _level_done(completed, region):
			return true
	return false

## Every demonstration this save counts as seen, in catalog order.
static func seen_ids(data: Dictionary) -> Array:
	return CATALOG.keys().filter(func(id: String) -> bool: return seen(data, id))
