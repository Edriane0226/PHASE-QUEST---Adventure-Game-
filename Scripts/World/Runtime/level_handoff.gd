class_name LevelHandoff
extends Node
## Moves the player on when a level is finished. After a level's final outcome is saved (PlayerSave.level_finished)
## and everything it set off has played (its scene, "What changed?", the achievement toast, the boat or the lift, the
## last spoken line), and after a short quiet moment, the completion card shows. "Go on" (or its countdown) moves the explorer to the next level's entry: a short walk along
## the trail when the trail is short and the explorer stands at its start, the film of the lift, or a fade and a cut.
## "Stay here" keeps them in the level; the trail and fast travel still work later.
##
## Never moves while carrying, during a scene, or into a level world_access.gd does not allow. The completion is
## already saved before the card opens; the arrival is saved at the cut (as fast travel does), and a failed save puts
## the explorer back where they stood. A reload during the move cancels it and puts the explorer back at its start.
## Reduced Effects: no walk and no fade, only a cut.

const CONTENT := preload("res://Scripts/Content/Campaign/level_handoff.gd")
const CARD := preload("res://Scripts/UI/Transitions/completion_card.gd")
const REGIONS := preload("res://Scripts/Content/Campaign/world_subregions.gd")

const REDUCED_EFFECTS := "level1_reduced_effects"

## Walking pace along the trail, in ground pixels per second.
const WALK_SPEED := 150.0

## A trail longer than this is not walked; the explorer travels with a fade instead.
const WALK_LIMIT := 1000.0

## The explorer must stand this close to the trail's start for the walk.
const WALK_REACH := 120.0
const FADE_SECONDS := 0.4

## Nothing may play for this long before the card opens, so it never comes in the gap between two scenes.
const QUIET_SECONDS := 0.8

## The longest wait for a line on the HUD or an achievement slip. Lines last 4 seconds, but some messages stay up until
## the next one, and a slip waits until the explorer stands still.
const LINE_LIMIT := 9.0

var input: Node
var world: Node
var profile: Node
var card: Control
var cover: ColorRect

## "" (nothing), "waiting" (for the level's scene to end), "card", "walk", "fade" or "ride" (the film of the lift).
var state := ""
var finished_id := ""
var next_id := ""

## How the last hand-off ended: "arrived", "stayed", "closed", "blocked", "failed", "canceled" or "ending".
var outcome := ""
var _path: PackedVector2Array = PackedVector2Array()
var _walked := 0.0
var _from := ""
var _back := Vector2.ZERO
var _target := Vector2.INF

## Length of the last trail walk_path measured (INF when the explorer is not beside a trail).
var trail_left := INF
var _tween: Tween
var _quiet := 0.0
var _line_wait := 0.0

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(owner_input: Node, host: Node, store: Node, layer_parent: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	input = owner_input
	world = host
	profile = store
	cover = ColorRect.new()
	cover.name = "HandoffFade"
	cover.color = Color(.02, .03, .04, 0.0)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.process_mode = Node.PROCESS_MODE_ALWAYS
	layer_parent.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.hide()
	card = CARD.new()
	card.name = "CompletionCard"
	layer_parent.add_child(card)
	card.chosen.connect(_chosen)
	profile.level_finished.connect(_level_finished)
	profile.restored.connect(cancel)

## Like the demonstrations: only in a window, so headless route checks keep their timing. A check that tests the
## hand-off sets the world meta "force_handoff".
func enabled() -> bool:
	if not is_instance_valid(world) or world.demonstration_mode or world.get("development_preview") == true:
		return false
	return DisplayServer.get_name() != "headless" or world.get_meta("force_handoff", false)

func busy() -> bool:
	return state in ["walk", "fade"]

func _level_finished(zone: String, level: int) -> void:
	if not enabled():
		return
	var id := CONTENT.region_for(zone, level)
	if id.is_empty():
		return
	cancel()
	finished_id = id
	next_id = CONTENT.next_of(id)
	# The last level of the game: the Phaseworks Core's own completion panel is the ending.
	if next_id.is_empty():
		outcome = "ending"
		return
	state = "waiting"
	outcome = ""
	_quiet = 0.0
	_line_wait = 0.0

func _process(delta: float) -> void:
	match state:
		"waiting":
			if not scene_over():
				_quiet = 0.0
				_line_wait = 0.0
			elif line_showing() and _line_wait < LINE_LIMIT:
				_quiet = 0.0
				_line_wait += delta
			else:
				_quiet += delta
				if _quiet >= QUIET_SECONDS:
					_show_card()
		"walk":
			_advance_walk(delta)
		"ride":
			if world._transit.is_empty():
				state = ""
				outcome = "arrived" if world.active_subregion_id == next_id else "failed"
		# Closed from outside (a fall, a reload): nothing moves.
		"card":
			if input.modal != "completion":
				card.close()
				state = ""
				outcome = "canceled"

## Everything the completion set off has played: no panel, scene, toast, arrival title, fog lifting, boat or lift
## ride, waiting demonstration, and nothing in the explorer's hands.
func scene_over() -> bool:
	if not world.get("_transit") is Dictionary or not world._transit.is_empty():
		return false
	if world.player.carrying or not input._demo_queue.is_empty():
		return false
	# The level's story Solve scene, and any scene waiting, play before the card.
	if is_instance_valid(input.story) and input.story.holds_card(finished_id):
		return false
	return input.demonstration_ready()

## Something is still being said without holding the game: a line on the HUD, a line of the level that waits for its
## turn, or an achievement slip that is up or about to come.
func line_showing() -> bool:
	if not input.feedback.is_empty() or not profile.achievement_toasts().is_empty():
		return true
	var chunk: Node = world.chunks.get(finished_id + ".shell")
	var provider: Node = chunk.runtime_provider if is_instance_valid(chunk) else null
	var later: Variant = provider.get("_later") if is_instance_valid(provider) else null
	return later is String and not later.is_empty()

## The same rule the trail and fast travel use: world_access.gd allows the level, the save has it unlocked, and the
## explorer is free to go.
func move_allowed(id: String) -> bool:
	if id.is_empty() or world.access == null or not world.access.allowed(id):
		return false
	if not REGIONS.can_enter_campaign(profile, id):
		return false
	return not world.player.carrying and world._transit.is_empty() and not world.dead and world.hp > 0

## The next level's entry: where its trail arrives, else its first checkpoint.
func arrival(id: String) -> Vector2:
	var entry: Array = REGIONS.definition(id).get("entry", [])
	if entry.size() == 2 and world.valid_landing(Vector2(entry[0], entry[1])) \
			and world.access.region_at(Vector2(entry[0], entry[1])) == id:
		return Vector2(entry[0], entry[1])
	var c0: Vector2 = world.checkpoint_anchor(id, "C0")
	return c0 if c0.is_finite() and world.valid_landing(c0) else Vector2.INF

func _show_card() -> void:
	var arrived: bool = world.active_subregion_id == next_id
	var allowed := move_allowed(next_id) and arrival(next_id).is_finite()
	var words: Dictionary = CONTENT.card(finished_id).duplicate()
	# The story's Hook for this level, where it is written, in place of the card's own line.
	var hook: String = input.STORY.hook_text(finished_id, profile.data, str(profile.data.get("player_name", "")))
	if not hook.is_empty():
		words.speaker = ""
		words.line = hook
		if is_instance_valid(input.story) and input.story.enabled():
			input.story.mark_seen(finished_id + ".hook")
	var row: Dictionary = REGIONS.definition(finished_id)
	var next_name := str(REGIONS.definition(next_id).get("name", ""))
	var note := ""
	if arrived:
		note = "You have arrived at %s." % next_name
	elif not allowed:
		note = "The way on to %s is still closed." % next_name
	input.open_completion()
	card.present(
		{
			"region": finished_id,
			"title": "%s complete" % row.get("name", "Level"),
			"stars": profile.total_stars(),
			"learned": words.get("learned", ""),
			"speaker": words.get("speaker", ""),
			"line": words.get("line", ""),
			"next_name": next_name,
			"can_go": allowed and not arrived,
			"note": note
		}
	)
	state = "card"

func _chosen(action: String) -> void:
	if state != "card" or input.modal != "completion":
		return
	card.close()
	input.close_panel()
	match action:
		"go":
			_start_move()
		"stay":
			state = ""
			outcome = "stayed"
			input.feedback = "Follow the trail to %s when you are ready." % REGIONS.definition(next_id).get("name", "the next level")
			input.refresh()
		_:
			state = ""
			outcome = "arrived" if world.active_subregion_id == next_id else "closed"

func _reduced() -> bool:
	return profile.data.get("extras", {}).get(REDUCED_EFFECTS, false)

func _start_move() -> void:
	_target = arrival(next_id)
	if not move_allowed(next_id) or not _target.is_finite():
		state = ""
		outcome = "blocked"
		return
	_from = world.active_subregion_id
	_back = world.player.position
	# The way to the Laboratory is the lift, and its ride is a film. connected_world.gd lands and saves.
	if world.has_method("ride_on") and world.ride_on(finished_id, next_id):
		state = "ride"
		return
	_path = PackedVector2Array() if _reduced() else walk_path()
	if not _path.is_empty():
		if not input.begin_cutscene("handoff_walk"):
			state = ""
			outcome = "blocked"
			return
		state = "walk"
		_walked = 0.0
		return
	if not input.begin_cutscene("handoff_fade"):
		state = ""
		outcome = "blocked"
		return
	state = "fade"
	if _reduced():
		_cut()
		_end_move()
		return
	cover.show()
	cover.color.a = 0.0
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(cover, "color:a", 1.0, FADE_SECONDS)
	_tween.tween_callback(func(): _cut())
	_tween.tween_property(cover, "color:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(func(): cover.hide(); _end_move())

## The trail from where the explorer stands to the next level: they step onto the nearest point of the trail and
## follow the rest of it to its end in the next level. Only when they stand beside the trail, the rest is short, and
## every point and segment lies in an allowed level. Empty means travel with a fade instead. Sets the arrival point
## to the trail's end when that is good ground in the next level.
func walk_path() -> PackedVector2Array:
	trail_left = INF
	for c: Dictionary in world.connections:
		if c.get("source") != finished_id or c.get("destination") != next_id or c.get("kind") != "walk":
			continue
		var line: Array = c.get("polyline", [])
		if line.size() < 2:
			continue
		# A level whose way out leads through a room gives the walk its own first points.
		var points := PackedVector2Array([world.player.position])
		var chunk: Node = world.chunks.get(finished_id + ".shell")
		var provider: Node = chunk.runtime_provider if is_instance_valid(chunk) else null
		if is_instance_valid(provider) and provider.has_method("way_out"):
			points.append_array(provider.way_out(world.player.position))
		if points.size() > 1 and points[0].distance_to(points[1]) > WALK_REACH:
			continue
		var here: Vector2 = points[-1]
		var outdoors := points.size() # the walk through a room does not count toward the limit
		var join := Vector2.INF
		var after := 0
		for i in range(1, line.size()):
			var q := Geometry2D.get_closest_point_to_segment(
				here,
				Vector2(line[i - 1][0], line[i - 1][1]),
				Vector2(line[i][0], line[i][1])
			)
			if not join.is_finite() or here.distance_to(q) < here.distance_to(join):
				join = q
				after = i
		if here.distance_to(join) > WALK_REACH:
			continue
		points.append(join)
		for i in range(after, line.size()):
			points.append(Vector2(line[i][0], line[i][1]))
		var end: Vector2 = points[-1]
		if world.valid_landing(end) and world.access.region_at(end) == next_id:
			_target = end
		elif points[-1].distance_to(_target) > 1.0:
			points.append(_target)
		var length := 0.0
		for i in range(outdoors, points.size()):
			length += points[i - 1].distance_to(points[i])
		trail_left = length
		if length > WALK_LIMIT:
			return PackedVector2Array()
		for i in points.size():
			var owner: String = world.access.region_at(points[i])
			if not owner.is_empty() and not world.access.allowed(owner):
				return PackedVector2Array()
			if i > 0 and not world.access.segment_clear(points[i - 1], points[i]):
				return PackedVector2Array()
		return points
	return PackedVector2Array()

func _advance_walk(delta: float) -> void:
	if input.modal != "handoff_walk":
		cancel()
		return
	var actor: Node = world.player
	_walked += WALK_SPEED * delta
	var left := _walked
	var at := _path[-1]
	var heading := Vector2.ZERO
	for i in range(1, _path.size()):
		var span := _path[i - 1].distance_to(_path[i])
		if left <= span:
			at = _path[i - 1].lerp(_path[i], left / maxf(span, 0.001))
			heading = _path[i] - _path[i - 1]
			break
		left -= span
	var moved: float = actor.position.distance_to(at)
	actor.position = at.round()
	if not heading.is_zero_approx():
		actor._facing = actor._direction_from_vector(heading)
	actor._play("walk")
	actor._advance_grounded_gait("walk", moved)
	actor._sync_ground_support()
	actor._display_floor = move_toward(actor._display_floor, actor._floor_height, 320 * delta)
	actor.animated_sprite.position = actor._visual_home - Vector2(0, actor._display_floor)
	if heading.is_zero_approx():
		_cut()
		_end_move()

## Puts the explorer at the next level's entry and saves the arrival. A failed save puts them back.
func _cut() -> void:
	if not move_allowed(next_id) or not world.activate(next_id, _target):
		_put_back()
		outcome = "blocked"
		return
	if not profile.enter_world_subregion(world, next_id):
		_put_back()
		outcome = "failed"
		input.feedback = "The way on could not be saved. Follow the trail to %s." % REGIONS.definition(next_id).get("name", "the next level")
		return
	outcome = "arrived"

func _put_back() -> void:
	if world.access.allowed(_from) and world.valid_landing(_back):
		world.activate(_from, _back)
	else:
		world._recover_allowed()

func _put_back_saved() -> void:
	var location: Dictionary = profile.world_record().get("location", {})
	var id := str(location.get("subregion", ""))
	var saved: Variant = location.get("position")
	var at := Vector2.INF
	if saved is Vector2:
		at = saved
	elif saved is Array and saved.size() == 2:
		at = Vector2(saved[0], saved[1])
	if id in [_from, next_id] and at.is_finite() and world.access.allowed(id) and world.valid_landing(at):
		if world.active_subregion_id != id or world.player.position != at:
			world.activate(id, at)
	elif world.active_subregion_id != _from or world.player.position != _back:
		_put_back()

func _end_move() -> void:
	var kind := "handoff_walk" if state == "walk" else "handoff_fade"
	state = ""
	world.player.animated_sprite.position = world.player._visual_home - Vector2(0, world.player._display_floor)
	input.end_cutscene(kind)

## Stops whatever is under way. During a move the explorer goes back to where the save has them: the start of the
## move, or (where crossing a border saves the place) the last place saved on the way.
func cancel() -> void:
	var moving := busy()
	if is_instance_valid(_tween):
		_tween.kill()
	_tween = null
	if is_instance_valid(cover):
		cover.hide()
		cover.color.a = 0.0
	if state == "card" and is_instance_valid(card):
		card.close()
	if moving:
		_put_back_saved()
		outcome = "canceled"
		if input.modal in ["handoff_walk", "handoff_fade"]:
			input.end_cutscene(input.modal)
	elif state in ["waiting", "card", "ride"]:
		outcome = "canceled"
	state = ""
