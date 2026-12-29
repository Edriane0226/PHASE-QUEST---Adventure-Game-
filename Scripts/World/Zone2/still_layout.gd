extends RefCounted
## Z2L4 Returning Stream (ADV-05, 7 December 2026, docs/plans/pixel-art/adv-05/z2l4/layout-plan.md): where the solar
## still puzzle stands, on the stream's west bank just below Finn's dam. World ground units. The ground near the stream
## is flat grass at height 20; the stream is a gap in the ground (water) that runs south from about (10420, 7470) to
## about y 8700. A lattice step along a is (20, 10), along b is (-20, 10).
##   still   the solar still, centre STILL: a stone-kerbed salty pond (a -1.5 to 1.5, b -1 to 1) under a lean-to
##           glass roof, with a gutter along its low (south-east) edge and a trough out along a to the stream bed.
##   shade   the canvas sun shade on its oak frame over the still, rolled up at the back when open; its winch in front
##           (a -0.6, b 1.6). PX-31 (28 December 2026) drew the set larger: the frame's posts are the footprint now.
##   spring  a mossy rock north-west of the still, with the cold spring; an iron pipe from it to the spray pipe along the
##           roof's top edge, and the brass tap wheel on the pipe.
##   dam     Finn's plank dam across the stream along a, centre DAM, a -3.1 to 3.1. Above it the stream's head stays
##           water; below it the bed is dry until the stream comes back.
## Read by still_assembly.gd, still_works.gd, returning_stream_world.gd and the tools.

const STILL := Vector2(10290, 7795)
const DAM := Vector2(10450, 7692)
const DAM_HALF := 3.1
## The still's footprint in lattice units about STILL.
const FOOT := [-1.75, 1.75, -1.25, 1.25]
## The dry bed: the stream's water below the dam line, inside this box (the stream ends near y 8700, above the
## southern bridge). Cut into slices from the dam down, so the stream can come back one slice at a time.
const BED_BOTTOM := 8705.0
const BED_LEFT := 10250.0
const BED_RIGHT := 10640.0
const SLICES := 5

static func lat(a: float, b: float) -> Vector2:
	return Vector2((a - b) * 20.0, (a + b) * 10.0)

## The dam's line: y on it at x.
static func dam_y(x: float) -> float:
	return DAM.y + 0.5 * (x - DAM.x)

static var ROCK := STILL + lat(-3.7, 0.0)
static var WINCH := STILL + lat(-0.6, 1.6)

## Places of the things, the checkpoints, the exit and the story, in world units.
static var PLACES := {
	"still": STILL,
	"pond": STILL,
	"roof": STILL + Vector2(-4, -12),
	"shade": WINCH,
	"rock": ROCK,
	"tap": ROCK + lat(0.3, 0),
	"trough_end": STILL + lat(3.9, -0.58),
	"dam": DAM,
	"dam_west": DAM - lat(DAM_HALF, 0),
	"dam_east": DAM + lat(DAM_HALF, 0),
	"finn": Vector2(10536, 7716),
	"finn_gone": Vector2(10700, 7640),
	"note": DAM + lat(1.2, 0),
	"C1": Vector2(10215, 7835),
	"C2": Vector2(10590, 7476),
	"exit": Vector2(10539.7, 7517.99),
}

## Where the explorer stands to use each thing: beside it, in front, never inside it.
static var STANDS := {
	"shade": STILL + lat(-0.9, 2.6),
	"tap": ROCK + lat(-0.6, 2.2),
	"exit": Vector2(10539.7, 7517.99),
}

## Seconds of sun before the pond shimmers; of cool glass over a steaming pond before drops show, and before they run
## into the trough; of running before the stream comes back; for the stream to fill down its bed. How long Cryo keeps
## the pond cold; how long a wrong setting runs before Reed asks.
const SUN_SECONDS := 2.0
const DROPS_AFTER := 2.0
const RUN_AFTER := 3.0
const RETURN_AFTER := 6.0
const FILL_SECONDS := 4.0
const POND_COLD := 8.0
const WRONG_AFTER := 6.0

## The still's footprint as a polygon.
static func still_poly() -> PackedVector2Array:
	var f: Array = FOOT
	return PackedVector2Array([STILL + lat(f[0] - 0.06, f[2] - 0.06), STILL + lat(f[1] + 0.06, f[2] - 0.06),
		STILL + lat(f[1] + 0.06, f[3] + 0.06), STILL + lat(f[0] - 0.06, f[3] + 0.06)])

## The trough, a thin strip along a from the still's east corner to its end over the bed.
static func trough_poly() -> PackedVector2Array:
	var a := STILL + lat(1.85, -0.85)
	var b := STILL + lat(3.4, -0.85)
	var c := STILL + lat(3.4, -0.3)
	var d := STILL + lat(1.85, -0.3)
	return PackedVector2Array([a, b, c, d])

## The dam, a thin wall along a, running a little into both banks.
static func dam_poly() -> PackedVector2Array:
	var h := DAM_HALF + 0.3
	return PackedVector2Array([DAM + lat(-h, -0.12), DAM + lat(h, -0.12), DAM + lat(h, 0.12), DAM + lat(-h, 0.12)])

## A slice of the bed's box: k from 0 (by the dam) to SLICES - 1 (the far end). Each runs from the dam's line, or the
## slice above, down.
static func slice_box(k: int) -> PackedVector2Array:
	var depth := (BED_BOTTOM - DAM.y) / SLICES
	var y0 := DAM.y + depth * k
	var y1 := DAM.y + depth * (k + 1)
	if k == 0:
		return PackedVector2Array([Vector2(BED_LEFT, dam_y(BED_LEFT)), Vector2(BED_RIGHT, dam_y(BED_RIGHT)),
			Vector2(BED_RIGHT, y1), Vector2(BED_LEFT, y1)])
	return PackedVector2Array([Vector2(BED_LEFT, y0), Vector2(BED_RIGHT, y0), Vector2(BED_RIGHT, y1), Vector2(BED_LEFT, y1)])
