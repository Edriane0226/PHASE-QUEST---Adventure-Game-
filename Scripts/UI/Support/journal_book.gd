class_name JournalBook
extends RefCounted
## What the Journal shows, as a model for support_panels.gd. The game (world_input.gd) and the title menu
## (main_menu_runtime.gd) open the same book: Profile, a trail for each land, Badges, Notes. It only reads the save.

const PANELS := preload("res://Scripts/UI/Support/support_panels.gd")
const TEACHING := preload("res://Scripts/World/Learning/professor_content.gd")
const LEVELS := preload("res://Scripts/Content/Campaign/level_handoff.gd")
const STORY := preload("res://Scripts/Content/Campaign/story.gd")
const DEMOS := preload("res://Scripts/Content/Learning/demonstrations.gd")
const HEAT_PARTICLES := preload("res://Scripts/Content/Learning/heat_particles.gd")

const LANDS := [
	["gardens", "Gardens", "Melting Gardens"],
	["vale", "Vale", "Sunpetal Vale"],
	["laboratory", "Laboratory", "Heat and Particles Laboratory"]
]

## rename: the Profile page has "Change name". Only the title menu asks for it, not the game.
## at: where the book was left, as {"tab", "selected"}, so a scene played from it returns to the same page.
static func model(profile: Node, at := {}, rename := false) -> Dictionary:
	var journal: Dictionary = PANELS.journal_model(profile)
	var trail := _trails(journal.rows)
	var entries: Array = [{"id": "profile", "tab": "profile", "title": "Ranks", "ranks": true}]
	entries.append_array(trail.entries)
	entries.append_array(_badges(journal.badges))
	entries.append_array(_notes(profile))
	var tabs: Array = [{"id": "profile", "title": "Profile", "profile": _profile(profile, journal.badges, rename)}]
	tabs.append_array(trail.tabs)
	tabs.append_array([{"id": "badges", "title": "Badges"}, {"id": "notes", "title": "Notes"}])
	return {"title": "Journal", "library": true, "tabs": tabs, "tab": str(at.get("tab", "profile")), "entries": entries,
		"selected": str(at.get("selected", "profile")), "body": "", "rows": [], "badges": [], "actions": []}

## The window for a new name, opened from the Profile page on the title menu.
static func name_window(profile: Node) -> Dictionary:
	return {
		"title": "Change your name",
		"body": "This is your name in the Journal and in the story.",
		"field": {"value": str(profile.data.get("player_name", ""))},
		"rows": [],
		"badges": [],
		"settings": [],
		"search": false,
		"actions": [{"id": "save_name", "label": "Save", "enabled": true}]
	}

## Keeps the name written in the window. Returns what went wrong, or nothing.
static func keep_name(profile: Node, written: String) -> String:
	if written.strip_edges().is_empty():
		return "Write your name first."
	return "" if profile.set_player_name(written) else str(profile.last_error)

static func _profile(profile: Node, badges: Array, rename: bool) -> Dictionary:
	var stars: int = profile.total_stars()
	var rank: int = profile.rank_index()
	var lands: Array = []
	for land in 3:
		var done: Array = []
		for level in range(1, 7):
			done.append(profile.is_level_complete(profile.ZONES[land], level))
		lands.append({"title": LANDS[land][2], "done": done})
	var ranks: Array = []
	for i in profile.RANKS.size():
		var short: int = profile.RANKS[i][2] - stars
		ranks.append(
			{
				"id": profile.RANKS[i][0],
				"title": profile.RANKS[i][1],
				"reached": i <= rank,
				"now": i == rank,
				"text": "Your rank now" if i == rank else (
					"Reached" if i < rank else "%d more star%s" % [short, "" if short == 1 else "s"]
				)
			}
		)
	return {
		"name": str(profile.data.get("player_name", "")).strip_edges() if profile.has_player_name() else "Explorer",
		"rename": rename and profile.has_player_name() and not profile.read_only,
		"rank": profile.rank_name(),
		"stars": stars,
		"lands": lands,
		"ranks": ranks,
		"found": [
			["Badges", "%d of %d" % [badges.filter(func(badge): return badge.earned).size(), badges.size()]],
			["Guides", str(TEACHING.library(profile.guide_records()).size())],
			["Stories", str(_scenes(profile).size())]
		]
	}

## A tab for each land and an entry for each of the eighteen levels. A land's tab opens at the level finished last there.
## rows: journal_model's, which name the levels done and the guides found in them.
static func _trails(rows: Array) -> Dictionary:
	var done := {}
	var guides := {}
	for row: Dictionary in rows:
		if row.has("region"):
			done[row.region] = row.title
		elif row.has("guide_for") and not guides.get_or_add(row.guide_for, []).has(row.title):
			guides[row.guide_for].append(row.title)
	var result := {"tabs": [], "entries": []}
	var next_found := false
	for land in 3:
		var count := 0
		var last := ""
		for place in 6:
			var id: String = LEVELS.ORDER[land * 6 + place]
			var name := str(TEACHING.REGISTRY.definition(id).get("name", id))
			var state := "done" if done.has(id) else ("locked" if next_found else "next")
			var entry := {
				"id": "row_" + id,
				"tab": LANDS[land][0],
				"place": place,
				"state": state,
				"title": name,
				"subtitle": "%s · Level\u00a0%d\u00a0of\u00a06" % [LANDS[land][2], place + 1],
				"photo": ""
			}
			if state == "done":
				count += 1
				last = entry.id
				entry.photo = id
				entry.detail_text = "You learned: " + str(LEVELS.card(id).get("learned", ""))
				if guides.has(id):
					entry.note = "In your Guides: " + ", ".join(guides[id])
			else:
				next_found = true
				entry.detail_text = "You have not finished this level yet. Its photo goes here when you do."
			result.entries.append(entry)
		result.tabs.append(
			{
				"id": LANDS[land][0],
				"title": LANDS[land][1],
				"trail": LANDS[land][0],
				"heading": LANDS[land][2],
				"count": "%d of 6 levels done" % count,
				"opens": last
			}
		)
	return result

static func _badges(badges: Array) -> Array:
	var entries: Array = [{"section": true, "title": "BADGES", "tab": "badges"}]
	for badge: Dictionary in badges:
		var found: Array = PANELS.BADGES.DEFINITIONS.filter(func(item): return item.id == badge.id)
		if found.is_empty():
			continue
		var item: Dictionary = found[0]
		var hidden: bool = item.get("hidden", false) and not badge.earned
		entries.append(
			{
				"id": "badge_" + str(badge.id),
				"tab": "badges",
				"title": "Hidden discovery" if hidden else item.name,
				"subtitle": "Earned" if badge.earned else (
					"Locked" if hidden else "Locked · %d / %d" % [int(badge.count), PANELS.BADGES.target(item)]
				),
				"detail_text": "Keep exploring to discover this achievement." if hidden else item.condition,
				"badge": {"kind": "hidden" if hidden else item.icon, "earned": badge.earned}
			}
		)
	return entries

## Every story scene seen so far that still has lines.
static func _scenes(profile: Node) -> Array:
	return STORY.seen_ids(profile.data).filter(
		func(id): return not STORY.scene(id, profile.data).get("lines", []).is_empty()
	)

static func _notes(profile: Node) -> Array:
	var entries: Array = []
	# The Field Log: every story scene seen so far, in the order it played, to read again.
	var scenes := _scenes(profile)
	if not scenes.is_empty():
		entries.append({"section": true, "title": "FIELD LOG"})
	for id: String in scenes:
		var lines: Array = STORY.scene(id, profile.data).lines
		var explorer := str(profile.data.get("player_name", "")).strip_edges()
		var first := str(lines[0][1]).replace("{name}", explorer if not explorer.is_empty() else "Explorer")
		entries.append(
			{
				"id": "story_" + id,
				"title": str(STORY.scene(id, profile.data).title),
				"subtitle": "Read again · " + first.left(40) + ("…" if first.length() > 40 else ""),
				"action": "replay_story"
			}
		)
	# Heat and Particles: the diagram, the flowcharts and the Lens views the learner has made.
	var made: Dictionary = HEAT_PARTICLES.record(profile.data.extras)
	if not made.diagram.is_empty() or not made.flowcharts.is_empty() or not made.looked.is_empty():
		entries.append({"section": true, "title": "HEAT AND PARTICLES"})
	if not made.diagram.is_empty():
		entries.append(
			{
				"id": "hp_diagram",
				"title": "Your change-of-state diagram",
				"subtitle": "Open it again",
				"action": "replay_heat_particles"
			}
		)
	for chart: String in made.flowcharts:
		entries.append(
			{
				"id": "hp_flowchart_" + chart,
				"title": str(HEAT_PARTICLES.FLOWCHARTS.get(chart, {}).get("title", chart)),
				"subtitle": "Your flowchart · open it again",
				"action": "replay_heat_particles"
			}
		)
	for key: String in made.looked:
		entries.append(
			{
				"id": "hp_look_" + key,
				"title": "Lens · " + HEAT_PARTICLES.token_name(key),
				"subtitle": "See the particles again",
				"action": "replay_heat_particles"
			}
		)
	# Every demonstration seen so far, to watch again.
	var demos: Array = DEMOS.seen_ids(profile.data)
	if not demos.is_empty():
		entries.append({"section": true, "title": "DEMONSTRATIONS"})
	for id: String in demos:
		entries.append(
			{
				"id": "demo_" + id,
				"title": str(DEMOS.definition(id).title),
				"subtitle": "Watch again",
				"action": "replay_demo"
			}
		)
	for entry: Dictionary in entries:
		entry.tab = "notes"
	return entries

## The Guides, the other book: every lesson found on the left, the chosen one on the right. Returns {"model", "record"}; the
## record is the chosen lesson's, for its demonstration (professor_content.gd preview), or empty with no Guides yet.
static func guides(profile: Node, selected := "") -> Dictionary:
	var entries: Array = []
	var chosen := {}
	for lesson: Dictionary in TEACHING.library(profile.guide_records()):
		entries.append({"id": lesson.id, "title": lesson.guide.title, "subtitle": lesson.level, "action": "open_guide"})
		if chosen.is_empty() and (selected.is_empty() or selected in lesson.keys):
			chosen = lesson
	var result := {
		"title": "Guides",
		"library": true,
		"entries": entries,
		"selected": chosen.get("id", selected),
		"search": false,
		"rows": [],
		"actions": []
	}
	if chosen.is_empty():
		result.body = "No guides yet. Professors add one each time they teach you something."
	else:
		result.merge(
			{
				"detail_title": chosen.guide.title,
				"speaker": chosen.guide.get("speaker", ""),
				"expression": "explaining",
				"body": chosen.guide.body
			}
		)
	return {"model": result, "record": chosen.get("record", {})}
