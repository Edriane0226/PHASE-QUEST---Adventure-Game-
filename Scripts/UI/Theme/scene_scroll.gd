class_name SceneScroll
extends ScrollContainer
## A scroll container that gives the engine's private fade nodes readable names.

func _ready() -> void:
	preload("res://Scripts/UI/Theme/quest_ui.gd").name_scroll_effects(self)
