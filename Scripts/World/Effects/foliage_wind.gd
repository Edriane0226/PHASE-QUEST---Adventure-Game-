class_name FoliageWind
extends Node
## Wind bends the Vale's foliage together (the Z2L2 crest and the open Vale). One shared material on the props of the
## sheets below (assets/shaders/world/foliage_wind.gdshader): a gust crosses the world from left to right and shifts
## their tops by one pixel. Presentation only. Still with Reduced Effects and while the game is paused. Zone 1's trees
## carry snow and stand still; Zone 3 has no foliage.

const SHADER := preload("res://assets/shaders/world/foliage_wind.gdshader")

const SHEETS := ["zone_2/tree_orchard", "zone_2/tree_ripe", "zone_2/tree_young", "zone_2/fruit_tree", "zone_2/reeds", "zone_2/flowers"]
const REDUCED_EFFECTS := "level1_reduced_effects"
var world: Node
var profile: Node
var material: ShaderMaterial
var clock := 0.0
var swaying: Dictionary = {}

## Looking at every prop once a second stalled a phone for a frame each second (about 2,300 props in Zone 2). A plant
## can only start to sway when it comes into the world or changes its sheet, and the director says when
## (prop_director.gd actor_changed), so only those props are looked at, on the next frame. The first look, when the
## director is found, takes all of them.
var _watched: Node
var _changed: Dictionary = {}

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	profile = host.get_node("/root/PlayerSave")
	name = "FoliageWind"
	material = ShaderMaterial.new()
	material.shader = SHADER

func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	var reduced: bool = profile.data.get("extras", {}).get(REDUCED_EFFECTS, false)
	if not get_tree().paused:
		clock += delta
	material.set_shader_parameter("wind_clock", clock)
	material.set_shader_parameter("strength", 0.0 if reduced else 1.0)
	_look_at_changed()

func _actor_changed(actor: Node2D) -> void:
	_changed[actor] = true

func _look_at_changed() -> void:
	var light: Node = world.get("light_pass")
	var director: Node = world.get("prop_art")
	if light == null or director == null:
		return
	if director != _watched:
		_watched = director
		director.actor_changed.connect(_actor_changed)
		for actor: Variant in director.actors:
			_look_at(light, actor)
	if _changed.is_empty():
		return
	var changed := _changed
	_changed = {}
	for actor: Variant in changed:
		_look_at(light, actor)

func _look_at(light: Node, actor: Variant) -> void:
	if not is_instance_valid(actor) or swaying.has(actor):
		return
	if not light._sheet_name(actor) in SHEETS:
		return
	swaying[actor] = true
	(actor as CanvasItem).material = material
