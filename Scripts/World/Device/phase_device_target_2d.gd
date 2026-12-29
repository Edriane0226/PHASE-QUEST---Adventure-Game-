class_name PhaseDeviceTarget2D
extends Node2D
## A thing in the world that the Phase Device can change. It checks range and conditions, counts the exposure, and
## offers the outcome to its level to save.

const EXPOSURE = preload("res://Scripts/World/Device/phase_device_exposure.gd")
const DEVICE = preload("res://Scripts/Content/Save/phase_device_progress.gd")
const RULES = preload("res://Scripts/Content/Save/phase_transition_rules.gd")

signal outcome_ready(outcome: Dictionary)
const TARGET_GROUP := "phase_device_targets"

# Same solid/low-obstacle/barrier layers as the shared player's ground mask.
const BLOCKER_MASK := 1 | 2 | 8
var hit_collider: CollisionObject2D
var _simulation = EXPOSURE.new()
var _source: Node
var _store: Node
var _attempt_id := ""
var _committed := false
var _sample_provider: Callable
var _flags_provider: Callable
@export var cue_radius := 14.0
var _preview_only := false

## Makes this a target for a Guide's demonstration. It can never save anything.
func configure_preview(spec: Dictionary, source: Node) -> bool:
	# A disposable adapter never has a store, attempt, live group or commit path.
	# Refuse to convert an already bound live target into a demonstration.
	if _store != null or is_in_group(TARGET_GROUP) or not is_instance_valid(source) \
			or source.get("demonstration_mode") != true:
		return false
	if not source.is_ancestor_of(self):
		return false
	if not _simulation.configure(spec):
		return false
	_source = source
	_preview_only = true
	_committed = false
	_attempt_id = ""
	return true

## A shot on a demonstration target.
func apply_preview_exposure(
	delta: float,
	muzzle: Node2D,
	mode: String,
	device: Dictionary,
	sample: Dictionary,
	flags: Dictionary,
	firing: bool
) -> Dictionary:
	if not is_inside_tree() or is_queued_for_deletion():
		return {"reason": "inactive_preview", "new_outcome": false}
	if not _preview_only or _store != null or not is_instance_valid(_source) \
			or _source.get("demonstration_mode") != true or not _source.is_ancestor_of(self):
		return {"reason": "not_preview", "new_outcome": false}
	if get_tree().paused or _source.get("preview_paused") == true or not firing:
		return {"reason": "inactive_preview", "new_outcome": false}
	var reason := geometry_reason(muzzle)
	if not reason.is_empty():
		return {"reason": reason, "new_outcome": false}
	# Same pure rules/exposure kernel; deliberately never emit outcome_ready.
	return _simulation.advance(delta, mode, device, sample, flags)

## What a demonstration target became, or {}.
func preview_outcome() -> Dictionary:
	return _simulation.outcome() if _preview_only and _store == null else {}

## Makes this a live target of a level, with its science spec and the save it reports to.
func configure(spec: Dictionary, source: Node, store: Node) -> bool:
	_preview_only = false
	_source = source
	_store = store
	_attempt_id = ""
	_committed = false
	if not _simulation.configure(spec):
		return false
	if not _live_source():
		return false
	_attempt_id = str(_store.data.active_run.get("attempt_id", ""))
	if _attempt_id.is_empty():
		return false
	var records: Variant = _store.data.active_run.get("state", {}).get("device_outcomes", {})
	if records is Dictionary:
		_committed = _simulation.restore_completed(records.get(spec.id))
	return true

func definition() -> Dictionary:
	return _simulation.definition()

## A plain spec value without the copy definition() makes (read many times a physics tick).
func spec_value(key: String, default: Variant = null) -> Variant:
	return _simulation.spec_value(key, default)

## How far the change is, from 0 to 1.
func exposure() -> float:
	return _simulation.exposure()

## Whether the level has saved this target's change.
func is_committed() -> bool:
	return _committed

## Gives the functions that read the sample and its conditions from the level.
func bind_live_context(sample_provider: Callable, flags_provider: Callable) -> bool:
	# Only explicitly configured targets participate in runtime aiming. Providers
	# read apparatus/sample state; presentation never supplies science conditions.
	_sample_provider = sample_provider
	_flags_provider = flags_provider
	if not _same_attempt() or not sample_provider.is_valid() or not flags_provider.is_valid():
		return false
	add_to_group(TARGET_GROUP)
	return true

## Whether this target is part of the given world, save and run.
func belongs_to(source: Node, store: Node) -> bool:
	return source == _source and store == _store and _same_attempt()

## Starts the target again after a save was loaded.
func reset_after_restore(source: Node, store: Node) -> void:
	if source != _source or store != _store:
		return
	var spec := definition()
	if spec.is_empty():
		return
	_simulation.configure(spec)
	_committed = false
	# New attempts require explicit level binding.
	if not _same_attempt():
		return
	var records: Variant = _store.data.active_run.get("state", {}).get("device_outcomes", {})
	if records is Dictionary:
		_committed = _simulation.restore_completed(records.get(spec.id))

## Why the target cannot be aimed at, as a short id. "" means it can.
func targeting_reason(source: Node, store: Node) -> String:
	if not belongs_to(source, store):
		return "inactive_attempt"
	if _committed:
		return "committed"
	# No copy
	if _simulation.has_outcome():
		return "awaiting_commit"
	if not _sample_provider.is_valid() or not _flags_provider.is_valid():
		return "missing_context"
	var sample: Variant = _sample_provider.call()
	var flags: Variant = _flags_provider.call()
	if not sample is Dictionary or not flags is Dictionary:
		return "missing_context"
	return RULES.eligibility(
		_simulation.spec_read_only(),
		_store.selected_device_mode(),
		_store.device_state(),
		sample,
		flags,
		_introduction_authorized()
	)

## One physics tick of a shot on this target. The conditions are read again first.
func apply_live_exposure(delta: float, muzzle: Node2D, source: Node, store: Node) -> Dictionary:
	var reason := targeting_reason(source, store)
	if not reason.is_empty():
		return {"reason": reason, "new_outcome": false}
	# Read again at the simulation boundary so a condition changed during an
	# aiming callback cannot become stale authorisation.
	var sample: Variant = _sample_provider.call()
	var flags: Variant = _flags_provider.call()
	if not sample is Dictionary or not flags is Dictionary:
		return {"reason": "missing_context", "new_outcome": false}
	return apply_exposure(delta, muzzle, sample, flags, true)

func _live_source() -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_source) \
			or not is_instance_valid(_store):
		return false
	if not _source.is_inside_tree() or not _store.is_inside_tree() or not _store.has_method("campaign_source"):
		return false
	var spec: Dictionary = _simulation.spec_read_only() # Read, not copied
	if _source.has_method("world_target_allowed") and not _source.world_target_allowed(self):
		return false
	return not spec.is_empty() and _source.is_ancestor_of(self) \
			and _store.campaign_source(_source, spec.zone, spec.level)

func _same_attempt() -> bool:
	return _live_source() and not _attempt_id.is_empty() and _store.data.active_run.get("attempt_id", "") == _attempt_id

func _introduction_authorized() -> bool:
	var spec: Dictionary = _simulation.spec_read_only() # Read, not copied
	var id: String = spec.get("introductory_milestone", "")
	if id.is_empty() or not DEVICE.MILESTONES.has(id):
		return false
	if not DEVICE.has_lesson(_store.data, DEVICE.MILESTONES[id]):
		return false
	if _source.has_method("world_introduction_authorized"):
		return _source.world_introduction_authorized(self, id)
	# A guided target may teach its capability only in the authored introduction.
	# Its puzzle receipt is still staged by the level's verified task callback.
	var contracts: Dictionary = _store.LEVEL_REGISTRY.definition(spec.zone, spec.level).get(
		"device_milestone_successes",
		{}
	)
	return contracts.has(id)

## Why the shot cannot reach (range, wall, place), as a short id. "" means it can.
func geometry_reason(muzzle: Node2D) -> String:
	if not is_instance_valid(muzzle) or not muzzle.is_inside_tree() or muzzle.is_queued_for_deletion():
		return "missing_muzzle"
	var player: Variant = _source.get("player") if is_instance_valid(_source) else null
	if not is_instance_valid(player) or not player is Node2D \
			or (muzzle != player and not player.is_ancestor_of(muzzle)):
		return "foreign_muzzle"
	if not muzzle.global_position.is_finite() or not global_position.is_finite():
		return "invalid_geometry"
	if _source.has_method("world_target_contact_allowed"):
		if not _source.world_target_contact_allowed(self):
			return "locked_border"
	elif is_instance_valid(player) and _source.has_method("world_contact_allowed") \
			and not _source.world_contact_allowed(player.global_position, global_position):
		return "locked_border"
	if muzzle.global_position.distance_to(global_position) > float(spec_value("max_range", 0)):
		return "out_of_range"
	var query := PhysicsRayQueryParameters2D.create(muzzle.global_position, global_position, BLOCKER_MASK)
	if _source.has_method("world_device_ray"):
		var grounded: Dictionary = _source.world_device_ray(muzzle.global_position, global_position, self)
		if not grounded.is_empty():
			query.from = grounded.from
			query.to = grounded.to
			query.exclude = grounded.exclude
	query.collide_with_areas = true
	query.hit_from_inside = true
	if player is CollisionObject2D:
		var exclusions: Array[RID] = query.exclude
		if not exclusions.has(player.get_rid()):
			exclusions.append(player.get_rid())
		query.exclude = exclusions
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	var own_endpoint := is_instance_valid(hit_collider) and (
		is_ancestor_of(hit_collider) or hit_collider.is_ancestor_of(self)
	)
	if not hit.is_empty() and (not own_endpoint or hit.collider != hit_collider):
		return "occluded"
	return ""

## Adds one tick of the device's effect to the simulation.
func apply_exposure(delta: float, muzzle: Node2D, sample: Dictionary, flags: Dictionary, firing: bool) -> Dictionary:
	if not _same_attempt():
		return {"reason": "inactive_attempt", "new_outcome": false}
	if _committed:
		return {"reason": "committed", "new_outcome": false}
	if get_tree().paused or _source.get("dead") == true:
		return {"reason": "inactive_gameplay", "new_outcome": false}
	if not firing:
		return {"reason": "not_firing", "new_outcome": false}
	var reason := geometry_reason(muzzle)
	if not reason.is_empty():
		return {"reason": reason, "new_outcome": false}
	var result: Dictionary = _simulation.advance(
		delta,
		_store.selected_device_mode(),
		_store.device_state(),
		sample,
		flags,
		_introduction_authorized()
	)
	if result.new_outcome:
		outcome_ready.emit(_simulation.outcome())
	return result

## The finished change, for the level to save. {} until there is one.
func verified_outcome(store: Node, source: Node) -> Dictionary:
	# With no outcome the answer is {} whatever the checks below say, and they change nothing, so skip them.
	if not _simulation.has_outcome():
		return {}
	if store != _store or source != _source or not _same_attempt() or get_tree().paused or _source.get("dead") == true:
		return {}
	return _simulation.outcome()

## The level saved the change, so the target is done.
func acknowledge_commit(store: Node, source: Node) -> void:
	if not verified_outcome(store, source).is_empty():
		_committed = true
