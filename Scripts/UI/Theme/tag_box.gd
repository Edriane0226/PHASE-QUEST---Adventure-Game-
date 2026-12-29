class_name TagBox
extends StyleBox
## A luggage tag as a StyleBox: the nine-slice tag (kit_tag) with one brass eyelet at its nose. The eyelet is a picture
## of its own, so it stays round on a tag of any height.
var tag: StyleBoxTexture
var eyelet: Texture2D

func _draw(canvas: RID, rect: Rect2) -> void:
	if tag == null:
		return
	tag.draw(canvas, rect)
	if eyelet == null:
		return
	var extent := eyelet.get_size()
	eyelet.draw_rect(canvas, Rect2((rect.position + Vector2(10, (rect.size.y - extent.y) / 2)).round(), extent), false)
