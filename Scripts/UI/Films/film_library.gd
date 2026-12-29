class_name FilmLibrary
extends RefCounted
## Knows which story scenes play as a film and makes each film the first time it is needed. To add a film, add its
## scenes to FILMS. The title menu keeps its own short list (journal_replay.gd), so that it loads a film only when asked.

const INTRO_FILM := preload("res://Scripts/UI/Films/intro_film.gd")
const BOAT_FILM := preload("res://Scripts/UI/Films/boat_film.gd")
const LIFT_FILM := preload("res://Scripts/UI/Films/lift_film.gd")
const ENDING_FILM := preload("res://Scripts/UI/Films/ending_film.gd")

## The first film of the game. It has one story only, so it needs no story id.
const PROLOGUE := "prologue"
## Every scene that plays as a film, and the script that plays it.
const FILMS := {
	PROLOGUE: INTRO_FILM,
	"Z1L6.voyage": BOAT_FILM,
	"crossing.vale": BOAT_FILM,
	"crossing.dock": BOAT_FILM,
	"Z2L6.ride": LIFT_FILM,
	"crossing.lab": LIFT_FILM,
	"crossing.engine": LIFT_FILM,
	"Z3L6.ending": ENDING_FILM
}
## The rides that play as a film, by connection: the first ride out, any later one, and the way back.
const RIDES := {
	"Z1L6--Z2L1": ["Z1L6.voyage", "crossing.vale", "crossing.dock"],
	"Z2L6--Z3L1": ["Z2L6.ride", "crossing.lab", "crossing.engine"]
}
## Later rides. They are not part of the story, so they are never saved as seen.
const TRIPS := ["crossing.vale", "crossing.dock", "crossing.lab", "crossing.engine"]
## The node name of each film.
const NAMES := {
	INTRO_FILM: "IntroFilm",
	BOAT_FILM: "BoatFilm",
	LIFT_FILM: "LiftFilm",
	ENDING_FILM: "EndingFilm"
}

var _films := {}

## Whether a scene plays as a film.
static func has_film(scene_id: String) -> bool:
	return FILMS.has(scene_id)

## Whether a scene is a later ride, outside the story.
static func is_trip(scene_id: String) -> bool:
	return TRIPS.has(scene_id)

## The film that plays a scene. It is added to [param parent] once and used again after that. [param on_turned] is
## called each time the player turns a page.
func film_for(scene_id: String, parent: Node, on_turned: Callable) -> Control:
	var script: GDScript = FILMS[scene_id]
	if not is_instance_valid(_films.get(script)):
		var made: Control = script.new()
		made.name = NAMES[script]
		parent.add_child(made)
		made.turned.connect(on_turned)
		_films[script] = made
	var film: Control = _films[script]
	if scene_id != PROLOGUE:
		film.story_id = scene_id
	return film
