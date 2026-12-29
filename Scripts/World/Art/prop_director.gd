class_name PropDirector
extends Node
## One clock for all animated props of a world. Presentation only: it reads saves and states, never writes them.

const ACTOR := preload("res://Scripts/World/Art/prop_actor.gd")
const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")

## Frames after a load, travel or restore in which props jump to their state instead of playing the change.
## Providers finish presenting a restored state within two frames.
const QUIET_FRAMES := 3

## Seconds before a loop outside the view is looked at again.
const OFF_SCREEN := 0.2
const REDUCED_EFFECTS := "level1_reduced_effects"
var world: Node
var profile: Node
var clock := 0.0
var reduced := false
var quiet := QUIET_FRAMES
var actors: Dictionary = {}

## A prop came into the world or changed its sheet. The light pass and the foliage wind look at that prop then, instead
## of looking at all of them (about 2,300 in Zone 2) every second.
signal actor_changed(actor: Node2D)
var _awake: Dictionary = {}
var _attempt := ""

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	profile = host.get_node("/root/PlayerSave")
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Providers choose their art first, so a state that lasts part of a frame never starts a clip.
	process_priority = 90
	reduced = _wants_reduced()
	_attempt = _attempt_id()
	profile.restored.connect(hush)
	profile.changed.connect(_profile_changed)
	host.subregion_changed.connect(_region_changed)

## Lets a sprite show pixel art whenever its asset has a sheet.
func attach(sprite: Sprite2D) -> Node2D:
	var actor: Node2D = sprite.get_node_or_null("PixelArt")
	if actor != null:
		return actor
	actor = ACTOR.new()
	actor.bind(self, sprite)
	sprite.add_child(actor)
	return actor

## Scenery that has no sheet costs nothing.
func attach_known(sprite: Sprite2D) -> void:
	if SHEET.for_texture(sprite.texture) != null:
		attach(sprite)

func enter(actor: Node2D) -> void:
	actors[actor] = true
	wake(actor)
	actor_changed.emit(actor)

func leave(actor: Node2D) -> void:
	actors.erase(actor)
	_awake.erase(actor)

func wake(actor: Node2D) -> void:
	if not actors.has(actor):
		return
	actor.due = 0.0
	_awake[actor] = true

## Hidden props wait here until they are seen again.
func sleep(actor: Node2D) -> void:
	_awake.erase(actor)

## A load, restore or journey begins. Running changes end where they lead.
func hush() -> void:
	quiet = QUIET_FRAMES
	# A prop with no change running already stands as it should.
	for actor: Node2D in actors:
		if not actor.steps.is_empty():
			actor.settle()

func _region_changed(_id: String) -> void:
	hush()

func _profile_changed() -> void:
	var attempt := _attempt_id()
	if attempt == _attempt:
		return
	_attempt = attempt
	hush()

func _attempt_id() -> String:
	return str(profile.data.active_run.get("attempt_id", ""))

func _wants_reduced() -> bool:
	return bool(profile.data.extras.get(REDUCED_EFFECTS, false))

func _loading() -> bool:
	if world.restoration_pending:
		return true
	var transition := get_node_or_null("/root/SceneTransition")
	return transition != null and transition.busy

func _process(delta: float) -> void:
	if _wants_reduced() != reduced:
		reduced = not reduced
		for actor: Node2D in actors:
			actor.settle()
			wake(actor)
	if _loading():
		quiet = QUIET_FRAMES
	# A pause holds every clip where it is. The state may still change and is followed.
	if not get_tree().paused:
		clock += delta
	var view := _view()
	for actor: Node2D in _awake.keys():
		if actor.due > clock and not actor.dirty:
			continue
		if actor.dirty:
			actor.follow(quiet > 0 or not actor.is_visible_in_tree())
		elif not actor.steps.is_empty() or actor.in_view(view):
			actor.advance()
		else:
			actor.due = clock + OFF_SCREEN
		if not actor.moving():
			_awake.erase(actor)
	if quiet > 0:
		quiet -= 1

func _view() -> Rect2:
	var viewport := get_viewport()
	return viewport.get_canvas_transform().affine_inverse() * viewport.get_visible_rect()
