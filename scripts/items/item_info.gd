class_name ItemInfo
extends RefCounted
## Every item: its name, the game it comes from, its HUD icon, and how likely
## it is from a box depending on your place. See docs/ITEMS.md.
##
## Odds are three weights: [front of the pack, middle, back]. Your place picks
## between them (blended), so the front gets attacks and defence and the back
## gets the boosts and the rare Homing Bomb. Only items marked `ready` (built)
## come out of boxes. "from" (0..1, optional): nobody further forward than
## that gets it at all, and it ramps up from there to the back.

const ITEMS := {
	"spikeball": {"name": "Spikeball", "game": "Bingit Hockey", "odds": [10.0, 8.0, 4.0], "ready": true},
	"shockwave": {"name": "Shockwave", "game": "Bingit Hockey", "odds": [5.0, 8.0, 7.0], "ready": true},
	"homing_bomb": {"name": "Homing Bomb", "game": "Bingit Hockey", "odds": [0.0, 0.5, 3.0], "ready": true},
	"aero_bubble": {"name": "Aero Bubble", "game": "Project Echo", "odds": [9.0, 5.0, 2.0], "ready": true},
	"sonar_pulse": {"name": "Sonar Pulse", "game": "Project Echo", "odds": [0.0, 4.0, 6.0], "ready": true},
	"beat_boost": {"name": "Beat Boost", "game": "Project Hop", "odds": [2.0, 7.0, 9.0], "ready": true},
	"paper_plane": {"name": "Paper Plane", "game": "Project Hop", "odds": [3.0, 7.0, 6.0], "ready": true},
	"sprout_swarm": {"name": "Sprout Swarm", "game": "Project Seedling", "odds": [1.0, 5.0, 7.0], "ready": true},
	"captains_whistle": {"name": "Captain's Whistle", "game": "Project Seedling", "odds": [3.0, 6.0, 5.0], "ready": true},
	"plant_bait": {"name": "Plant Bait", "game": "Project Seedling", "odds": [9.0, 5.0, 2.0], "ready": true},
	"bag_of_chips": {"name": "Bag of Chips", "game": "Share Simulator", "odds": [9.0, 6.0, 2.0], "ready": true},
	"emergency_beverage": {"name": "Emergency Beverage", "game": "Share Simulator", "odds": [3.0, 7.0, 10.0], "ready": true},
	"double_or_nothing": {"name": "Double or Nothing", "game": "Tingot Clicker", "odds": [2.0, 5.0, 6.0], "ready": true},
	"slow_mo": {"name": "Slow-Mo Replay", "game": "Tingot Clicker", "odds": [0.0, 0.0, 4.0], "from": 0.65, "ready": true},
	"grappling_hook": {"name": "Grappling Hook", "game": "Arena Cards", "odds": [0.0, 6.0, 7.0], "ready": true},
	"chain_lightning": {"name": "Chain Lightning", "game": "Arena Cards", "odds": [1.0, 5.0, 5.0], "ready": true},
	"star_pieces": {"name": "Star Pieces", "game": "Small Round World", "odds": [6.0, 7.0, 4.0], "ready": true},
	"leap_star": {"name": "Leap Star", "game": "Small Round World", "odds": [0.0, 0.0, 4.0], "from": 0.7, "ready": true},
}


static func icon(id: String) -> Texture2D:
	var path := "res://items/icons/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null


static func display_name(id: String) -> String:
	return str(ITEMS.get(id, {}).get("name", id))


static func ready_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in ITEMS:
		if ITEMS[id].ready:
			out.append(id)
	return out


## A weighted pick for someone in `place` (0 = first) of `count` racers.
## `skip`: items not to give out right now (Slow-Mo while one's about).
static func roll(place: int, count: int, rng: RandomNumberGenerator, skip: Array = []) -> String:
	var f := float(place) / maxf(count - 1, 1)   # 0 front .. 1 back
	var ids := ready_ids()
	var weights: Array[float] = []
	var total := 0.0
	for id in ids:
		var o: Array = ITEMS[id].odds
		var w := lerpf(float(o[0]), float(o[1]), f * 2.0) if f < 0.5 else lerpf(float(o[1]), float(o[2]), f * 2.0 - 1.0)
		if ITEMS[id].has("from"):
			var from := float(ITEMS[id].from)
			w = float(o[2]) * clampf((f - from) / (1.0 - from), 0.0, 1.0)
		if id in skip:
			w = 0.0
		weights.append(w)
		total += w
	if total <= 0.0:
		return ids[rng.randi() % ids.size()]
	var r := rng.randf() * total
	for i in ids.size():
		r -= weights[i]
		if r <= 0.0:
			return ids[i]
	return ids[ids.size() - 1]
