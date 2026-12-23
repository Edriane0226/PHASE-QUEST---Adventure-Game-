extends RefCounted
## ADV-05 Z2L1 (docs/plans/pixel-art/adv-05/z2l1/layout-plan.md): the Sunlit Landing re-laid around the harbour inlet
## where the boat comes in. World ground units. Read by sunlit_landing_world.gd and the tools.
##   sunny shelf  a low rock shelf north-east of the arrival (court1, a plateau raised 20): canopy, shutter,
##                reflector, the shallow tray and the float latch it covers
##   bathhouse    the old bathhouse up on a rise to the east (court2, a plateau raised 40): boiler and model wheel
##   jetty        at the inlet's tip by the arrival (court3, no plateau): the broken landing, the ice-packed crate,
##                the support over the tip, and the plank on the fenced tide rocks beyond it
## The support's gap is the old crossing's 128 by 74 box (canal_crossings.gd) at SPAN. Its west end is the only way in;
## rails, drawn as fences, close the tide rocks on the other three sides.
const SHELF := Vector2(8950, 5650)
const BATH := Vector2(9760, 6010)
const SPAN := Vector2(8424, 6530)
## The parts, at the offsets the courts had, so each still stands on its own level floor. At the jetty each part's
## ground origin lies 60 north of its point, so the crate, support and landing stand back from the inlet's edge.
const PARTS := {
	"canopy": SHELF + Vector2(0, -140), "shutter": SHELF + Vector2(99, -99), "reflector": SHELF + Vector2(-99, -99),
	"tray": SHELF + Vector2(140, 0), "float": SHELF + Vector2(-140, 0),
	"boiler": BATH + Vector2(140, 0), "turbine": BATH + Vector2(0, 140),
	"crate": Vector2(8200, 6520),
	"support": Vector2(8310, 6665), "plank": SPAN + Vector2(87, 0), "landing": Vector2(8250, 6560),
}
const PLACES := {
	"exit": Vector2(8215, 6615),
	"C1": Vector2(8790, 5770),
	"C2": Vector2(9590, 6150),
	"explore1": Vector2(8820, 6420),
	"explore2": Vector2(9980, 5800),
	"explore3": Vector2(8180, 5980),
}
## Plateau heights by station. The jetty keeps the shore's own level.
const PLATEAU := {"court1": 20.0, "court2": 40.0, "court3": 0.0}
## The world change: the boat comes round and ties up in the inlet beside the mended landing; a lantern on its post.
const BOAT := Vector2(8330, 6430)
const LANTERN := Vector2(8228, 6552)
