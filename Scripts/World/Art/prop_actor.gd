class_name PropActor
extends Node2D
## Draws one prop from its pixel sheet, at one art pixel per world unit.
## The sprite above belongs to its provider. Its texture is the asset ID and this node only follows it.
## A group or a state without a sheet keeps the old picture.

const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")

const CONTACT := Color(1, 1, 1, 0.34)
const CAST := Color(1, 1, 1, 0.26)
var director: Node
var sprite: Sprite2D

## A new sheet is told to the director (actor_changed), for the light pass and the foliage wind.
var sheet: RefCounted:
	set(value):
		if sheet == value:
			return
		sheet = value
		if director != null and director.actors.has(self):
			director.actor_changed.emit(self)
var entry: Dictionary = {}
var state := ""
var steps: Array = []
var frame := -1
var dirty := true

## The director leaves this prop alone until its clock reaches this time.
var due := 0.0
var _began := 0.0
var _snap := true

## Raises the art, not its shadow, by whole world units. Set by an idle motion such as pickup_idle.gd.
var lift := 0.0:
	set(value):
		if lift == value:
			return
		lift = value
		queue_redraw()

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(owner_director: Node, art: Sprite2D) -> void:
	director = owner_director
	sprite = art
	name = "PixelArt"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture_changed.connect(_art_changed)

func _art_changed() -> void:
	dirty = true
	director.wake(self)

func _enter_tree() -> void:
	_snap = true
	dirty = true
	director.enter(self)

func _exit_tree() -> void:
	director.leave(self)

## A district that was hidden shows the present state at once.
func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED or director == null or not is_inside_tree():
		return
	if is_visible_in_tree():
		follow(true)
		director.wake(self)
	else:
		settle()
		director.sleep(self)

func wanted() -> Dictionary:
	entry = SHEET.identify(sprite.texture)
	var art: RefCounted = null if entry.is_empty() else SHEET.of(entry.zone, entry.group)
	return {"sheet": art, "state": art.state_name(entry.state) if art != null else ""}

## Reads the asset ID that the provider chose last. Returns nothing to the provider.
func follow(at_once: bool) -> void:
	dirty = false
	var choice := wanted()
	var next: RefCounted = choice.get("sheet")
	if next == null or next.pose(choice.state).is_empty():
		_release()
		return
	var changed: bool = next != sheet
	var from := state
	sheet = next
	state = choice.state
	sprite.self_modulate.a = 0.0
	if changed:
		frame = -1
	if at_once or _snap or changed:
		_snap = false
		settle()
	elif from != state:
		_change(from)
	# The provider may scale its sprite for the old picture. Pixel art keeps whole units at the ground pivot.
	transform = sprite.transform.affine_inverse()
	queue_redraw()
	advance()

## A running clip ends first, then the newest state is reached from there.
func _change(from: String) -> void:
	var running := not steps.is_empty()
	var here: String = steps[0].to if running else from
	var next: Array = sheet.path(here, state) if here != state else []
	if running and (here == state or not next.is_empty()):
		steps = [steps[0]] + next
		return
	steps = next
	_began = director.clock

## The old picture returns, unchanged.
func _release() -> void:
	sheet = null
	state = ""
	steps.clear()
	frame = -1
	sprite.self_modulate.a = 1.0
	queue_redraw()

## Final look of the present state, without playing the change.
func settle() -> void:
	steps.clear()
	_began = 0.0
	if sheet != null:
		_rest()

func _rest() -> void:
	var pose: Dictionary = sheet.pose(state)
	if director.reduced:
		_show(pose.frames[0])
		return
	var now: Vector2 = SHEET.frame_at(pose, director.clock - _began, true)
	_show(int(now.x))
	due = director.clock + now.y

func advance() -> void:
	if sheet == null:
		return
	if director.reduced:
		steps.clear()
	while not steps.is_empty():
		var length: float = steps[0].length / steps[0].speed
		if director.clock - _began < length:
			var now: Vector2 = SHEET.frame_at(steps[0], (director.clock - _began) * steps[0].speed, false)
			_show(int(now.x))
			due = director.clock + now.y / steps[0].speed
			return
		_began += length
		steps.pop_front()
		queue_redraw()
	_rest()

func _show(value: int) -> void:
	if frame == value:
		return
	frame = value
	queue_redraw()

## False lets the director skip this prop until something changes.
func moving() -> bool:
	if dirty:
		return true
	if sheet == null or not is_visible_in_tree():
		return false
	return not steps.is_empty() or (not director.reduced and sheet.pose(state).frames.size() > 1)

func in_view(view: Rect2) -> bool:
	return sheet != null and view.intersects(Rect2(sprite.get_parent().global_position - sheet.pivot, sheet.cell))

func shown_state() -> String:
	return steps[0].to if not steps.is_empty() else state

func _draw() -> void:
	if sheet == null or frame < 0:
		return
	var dark: RefCounted = sheet.shadow
	if dark != null:
		var pose: Dictionary = dark.pose(dark.state_name(shown_state()))
		if not pose.is_empty():
			_stamp(dark, pose.frames[0], CAST)
		else:
			if dark.clips.has("idle_cast"):
				_stamp(dark, dark.clips.idle_cast.frames[0], CAST)
			if dark.clips.has("idle_contact"):
				_stamp(dark, dark.clips.idle_contact.frames[0], CONTACT)
	_stamp(sheet, frame, Color.WHITE, lift)

func _stamp(art: RefCounted, index: int, tint: Color, up := 0.0) -> void:
	draw_texture_rect_region(art.texture, Rect2(-art.pivot - Vector2(0, up), art.cell), art.rects[index], tint)
