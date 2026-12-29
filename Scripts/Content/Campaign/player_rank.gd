class_name PlayerRank
extends RefCounted
## The player's rank, worked out from the number of stars. Pure rules: no save and no screen.

## The ranks: [id, title, the stars it starts at]. Below the first there is no rank yet.
const RANKS := [["apprentice", "Apprentice", 6], ["researcher", "Researcher", 12], ["master", "Phase Master", 18]]

## The place in RANKS, or -1 for no rank yet.
static func index(stars: int) -> int:
	return RANKS.filter(func(rank): return stars >= rank[2]).size() - 1

## The rank in words.
static func title(stars: int) -> String:
	return "Unranked" if index(stars) < 0 else str(RANKS[index(stars)][1])

## How many stars the next rank still needs. 0 at the last rank.
static func stars_to_next(stars: int) -> int:
	var next := index(stars) + 1
	return 0 if next >= RANKS.size() else int(RANKS[next][2]) - stars
