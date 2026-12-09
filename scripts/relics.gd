class_name Relics
## The three stolen relics: where each one lies, what the altar calls it, and how the land answers when it comes home.
## The tower relic is the one the first chapter already had; the drowned relic lies in the swamp pond and the howling
## relic in the wolves' den, both in the forest.

const ALL := [
	{"id": "tower", "area": "ruins", "name": "the tower's relic", "where": "the Ruins",
		"hint": "It lies inside the ruined tower, on its pedestal."},
	{"id": "pond", "area": "forest", "name": "the drowned relic", "where": "the swamp",
		"hint": "It lies under the water in the swamp, out in the open pond."},
	{"id": "howling", "area": "keep", "name": "the howling relic", "where": "the Keep",
		"hint": "The thief lord keeps it behind the walls of the Keep on the ridge."},
]

## What the land does when a relic comes home (shown after the beam).
const HEAL_LINES := [
	"THE FIRST RELIC IS HOME.  Grass pushes up through the dead ground.",
	"THE SECOND RELIC IS HOME.  The water clears. Birds come back to the valley.",
	"THE THIRD RELIC IS HOME.  THE VALLEY REMEMBERS.",
]

static func site(id: String) -> Dictionary:
	for s in ALL:
		if s["id"] == id: return s
	return {}

static func count() -> int:
	return ALL.size()

## Relics already carried back to the altar.
static func returned() -> int:
	return GameState.relics_returned.size()

## The relic she is carrying (its site), or an empty dictionary.
static func carried() -> Dictionary:
	if GameState.relics_held.is_empty(): return {}
	return site(String(GameState.relics_held[0]))

## The next relic she has neither returned nor picked up (the objective points at this one).
static func next_site() -> Dictionary:
	for s in ALL:
		if GameState.relics_returned.has(s["id"]) or GameState.relics_held.has(s["id"]): continue
		if s["id"] == GameState.relic_stolen: continue
		return s
	return {}

static func is_returned(id: String) -> bool:
	return GameState.relics_returned.has(id)

static func is_held(id: String) -> bool:
	return GameState.relics_held.has(id)

## 0..1 how much of the land is healed (one third per relic).
static func heal_level() -> float:
	return float(returned()) / float(count())

## The objective line: what to do with the relic, or where the next one lies.
static func objective() -> String:
	if GameState.relic_stolen != "":
		return "A thief has taken %s. Kill him and take it back." % String(site(GameState.relic_stolen).get("name", "the relic"))
	var c := carried()
	if not c.is_empty():
		return "Return %s to the altar in the Forest." % c["name"]
	var n := next_site()
	if n.is_empty(): return ""
	return "Find %s in %s." % [n["name"], n["where"]]

## Wait: the forest sites are in the forest, so the objective names the area properly.
static func site_of(id: String) -> Dictionary:
	return site(id)
