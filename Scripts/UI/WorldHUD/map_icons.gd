extends RefCounted
## Small map marks as pixel rows. Each kind has its own shape, so colour is never the only sign.
const INK := Color("14141f")
const SHAPES := {
	"waypoint":["..#..",".#o#.","#ooo#",".#o#.","..#.."],
	"asleep":["..#..",".#.#.","#...#",".#.#.","..#.."],
	"checkpoint":["###","#o#","###"],
	"professor":[".#.","#o#",".#."],
	"entry":["#..","#o.","#.."],
	"exit":["..#",".o#","..#"],
	"lock":[".###.",".#.#.","#####","##o##","#####"],
	"goal":["..#..",".#o#.","#ooo#","..o..","..o.."],
	"done":["....#","...#o","#.#o.",".#o..","....."],
}
const FILL := {"waypoint":Color("f5b23c"),"asleep":Color("fff0a3"),"checkpoint":Color("e9e7db"),"professor":Color("8dbb5c"),
	"entry":Color("e9e7db"),"exit":Color("e9e7db"),"lock":Color("c2c5bb"),"goal":Color("f08a7c"),"done":Color("d6e489")}

## The middle of the mark is on the point. A pixel of the mark is a whole number of screen pixels.
static func stamp(canvas: CanvasItem, kind: String, at: Vector2, unit := 1.0, pulse := 0.0) -> void:
	var rows: Array = SHAPES.get(kind,SHAPES.checkpoint)
	var scale := canvas.get_viewport().get_screen_transform().get_scale().x
	var pixel := maxf(1.0,roundf(2.0*unit*scale))/scale
	var blink := kind == "asleep" and pulse > 0.0 and int(pulse*3.0)%2 == 0
	if kind == "asleep": draw_ring(canvas,at,pixel,blink)
	var corner := at-Vector2(rows[0].length(),rows.size())*pixel*0.5
	corner = (corner*scale).round()/scale
	canvas.draw_rect(Rect2(corner-Vector2.ONE*pixel,Vector2(rows[0].length()+2,rows.size()+2)*pixel),Color(INK,0.0))
	for pass_index in 2:
		for y in rows.size():
			for x in rows[y].length():
				var sign: String = rows[y][x]
				if sign == ".": continue
				var box := Rect2(corner+Vector2(x,y)*pixel,Vector2.ONE*pixel)
				if pass_index == 0: canvas.draw_rect(box.grow(pixel),INK)
				else: canvas.draw_rect(box,FILL[kind] if sign == "o" or kind in ["asleep","lock"] else FILL[kind].darkened(0.25))

static func draw_ring(canvas: CanvasItem, at: Vector2, pixel: float, wide: bool) -> void:
	var reach := 6.0 if wide else 4.5
	for k in 12:
		var spot := at+Vector2.from_angle(k*TAU/12.0)*reach*pixel
		canvas.draw_rect(Rect2((spot-Vector2.ONE*pixel*0.5),Vector2.ONE*pixel),Color("fff0a3"))
