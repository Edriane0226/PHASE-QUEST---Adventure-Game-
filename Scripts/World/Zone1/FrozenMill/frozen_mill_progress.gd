class_name FrozenMillProgress
extends RefCounted
## The saved state of the Frozen Mill, checked when it is read. A place or an opened Guide never proves that a part is
## done. Part 2 is the frozen race, Part 3 the sluice. `race` holds the three lumps of race ice, nearest the wheel
## first: 0 frozen, 1 clear. `hinges` holds the sluice's two hinges, true once thawed. `sluice_open` means the gate is
## raised and the mill runs. The version 1 fields for parts, winches, the cabinet and the pin stay in the save,
## unused.
const PARTS := ["gear", "crank", "brake_shoe"]
const DEFAULTS := {
	"route_version": 2,
	"bell_count": 0,
	"furnace_on": false,
	"part": "ground",
	"clear": false,
	"checkpoint": "C0",
	"workshop_version": 2,
	"workshop_parts": [0, 0, 0],
	"workshop_held": -1,
	"gear_thawed": false,
	"latch_thawed": false,
	"heavy_engaged": false,
	"light_count": 0,
	"cache_thawed": false,
	"crank": "cache",
	"walkback_open": false,
	"jump_records": {},
	"deaths": 0,
	"death_pending": false,
	"race": [0, 0, 0],
	"hinges": [false, false],
	"sluice_open": false
}

static func migrate(raw: Variant, completed: bool) -> Dictionary:
	if not raw is Dictionary:
		return {"version": 99, "legacy_original": raw}
	if raw.get("route_version", 2) not in [0, 1, 2] or raw.get("workshop_version", 1) not in [1, 2]:
		return {"version": 99, "legacy_original": raw}
	var s := DEFAULTS.duplicate(true)
	s.merge(raw.duplicate(true), true)
	if raw.get("workshop_version", 1) == 2:
		s.route_version = 2
		return {
			"version": 1,
			"subregion": "Z1L2",
			"components": {},
			"items": {},
			"legacy": s,
			"legacy_original": raw.duplicate(true)
		}
	s.workshop_version = 1
	if raw.is_empty() and completed:
		s.merge(
			{
				"bell_count": 3,
				"furnace_on": true,
				"part": "docked",
				"clear": true,
				"checkpoint": "C2",
				"workshop_parts": [2, 2, 2],
				"gear_thawed": true,
				"latch_thawed": true,
				"heavy_engaged": true,
				"light_count": 2,
				"cache_thawed": true,
				"crank": "installed",
				"walkback_open": true,
				"completion_only_recovery": true
			},
			true
		)
	elif raw.get("route_version", 0) != 2:
		if s.part not in ["ground", "held", "docked"]:
			return {"version": 99, "legacy_original": raw}
		s.bell_count = 3 if s.clear else ["ground", "held", "docked"].find(s.part)
		s.heavy_engaged = raw.get("mirror_a", 0) == 1 or s.cache_thawed
		var turns: Variant = raw.get("mirror_b", 0)
		if not turns is int:
			return {"version": 99, "legacy_original": raw}
		s.light_count = 2 if s.cache_thawed else mini(clampi(turns, 0, 3), 1)
	if not raw.has("workshop_version"):
		var cp: Variant = raw.get("checkpoint_progress", {})
		var c2: bool = s.checkpoint == "C2" or (
			cp is Dictionary and cp.get("unlock_sequence") is Array and "C2" in cp.unlock_sequence
		)
		if s.latch_thawed or c2:
			s.clear = true
			s.bell_count = 3
			s.workshop_parts = [2, 2, 2]
			s.gear_thawed = true
			s.latch_thawed = true
		elif s.gear_thawed:
			# Keep earned thaw; never invent placement.
			s.workshop_parts = [1, 0, 0]
	s.part = "docked" if s.clear else "ground" # Retired opening module is not new cargo.
	if not s.jump_records is Dictionary:
		return {"version": 99, "legacy_original": raw}
	# Same restoration rule as legacy apply_cache_state.
	if s.walkback_open:
		s.jump_records.z1_l2_j2 = true
	s.route_version = 2
	var result := {
		"version": 1,
		"subregion": "Z1L2",
		"components": {},
		"items": {},
		"legacy": s,
		"legacy_original": raw.duplicate(true)
	}
	return upgrade(result)

## Version 1 to 2. Placed parts become clear race lumps, nearest the wheel first; a part in hand is dropped.
## An installed pin means the sluice is open. Any other Part 3 progress starts again: hinges frozen, gate shut, bridge up.
static func upgrade(raw: Variant) -> Variant:
	if not raw is Dictionary or not raw.get("legacy") is Dictionary or raw.legacy.get("workshop_version") != 1:
		return raw
	var result: Dictionary = raw.duplicate(true)
	var s: Dictionary = result.legacy
	var parts: Variant = s.get("workshop_parts", [0, 0, 0])
	var placed := 0
	if parts is Array:
		for phase in parts:
			if phase is int and phase == 2:
				placed += 1
	if s.get("latch_thawed", false) is bool and s.latch_thawed:
		placed = 3
	if not s.get("clear", false):
		placed = 0
	s.race = [int(placed > 0), int(placed > 1), int(placed > 2)]
	s.latch_thawed = placed == 3
	s.gear_thawed = s.latch_thawed
	s.workshop_held = -1
	var opened: bool = s.get("crank") == "installed" and s.latch_thawed
	s.sluice_open = opened
	s.hinges = [opened, opened]
	s.walkback_open = opened
	if not opened and s.get("crank") == "held":
		s.crank = "cache"
	s.workshop_version = 2
	return result

static func supported(raw: Variant) -> bool:
	if not raw is Dictionary or raw.get("version") != 1 or raw.get("subregion") != "Z1L2" \
			or not raw.get("legacy") is Dictionary:
		return false
	var s: Dictionary = raw.legacy
	if s.get("route_version") != 2 or s.get("workshop_version") != 2:
		return false
	for field in ["furnace_on", "clear", "latch_thawed", "walkback_open", "death_pending", "sluice_open"]:
		if not s.get(field) is bool:
			return false
	if not s.get("bell_count") is int or s.bell_count < 0 or s.bell_count > 3:
		return false
	if not s.get("race") is Array or s.race.size() != 3:
		return false
	for phase in s.race:
		if not phase is int or phase not in [0, 1]:
			return false
	if not s.get("hinges") is Array or s.hinges.size() != 2:
		return false
	for hinge in s.hinges:
		if not hinge is bool:
			return false
	if not s.get("jump_records") is Dictionary or not s.get("deaths") is int or s.deaths < 0:
		return false
	# Downstream first: a lump can only be clear when every lump nearer the wheel is clear.
	for i in range(1, 3):
		if s.race[i] == 1 and s.race[i - 1] == 0:
			return false
	if s.race.has(1) and not s.clear:
		return false
	if s.latch_thawed != (s.race == [1, 1, 1]):
		return false
	if (s.hinges.has(true) or s.sluice_open) and not s.latch_thawed:
		return false
	if s.sluice_open and s.hinges != [true, true]:
		return false
	if s.walkback_open != s.sluice_open:
		return false
	return true

static func complete(s: Dictionary) -> bool:
	return s.get("clear", false) and s.get("race") == [1, 1, 1] and s.get("sluice_open", false)
