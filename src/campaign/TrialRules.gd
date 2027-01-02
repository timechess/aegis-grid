extends RefCounted

# IDs and one-based tier numbers are durable. Labels, diagram coordinates and
# risk values are never used as identities in a checkpoint or a collection.
const COST := {
	"plating":[1,2,3],
	"barrage":[1,2],
	"barrier":[2,3],
	"regrowth":[2,3],
	"cannon_resist":[1,2,3],
	"wake_resist":[1,2,3],
	"ram_resist":[1,2,3],
	"etch_resist":[1,2,3],
	"laser_resist":[1,2,3],
	"escort":[1,2,3],
	"veterancy":[1,2],
	"formation":[1,2,3],
	"nightmare":[3],
	"brownout":[1,2],
	"disrepair":[1,2],
	"outage":[1,2],
	"shortage":[1,2,3],
	"confusion":[2,3],
	"last_shield":[3],
	"suppression":[2],
	"grounded":[3],
	"heat":[1,2,3],
	"throttle":[3],
	"shutdown":[3],
	"pursuit":[1,2],
	"scorch":[1,2],
	"toll":[1,2],
	"cordon":[1,2],
	"thrust":[1,2],
	"thermal":[2,3],
	"shrapnel":[1,2],
	"legacy":[1,2],
	"rotation":[2],
	"reserves":[2,3],
	"embargo":[1,2],
	"remnant":[1,3],
	"ration":[1,2],
	"drought":[1,2],
	"blackout":[1,2],
	"drain":[1,2],
	"rust":[1,2],
	"wear":[1,2],
	"backlash":[1,2],
	"cold":[1,2],
	"fragile":[1,2],
	"cover":[1,2],
	"kite":[3],
	"jelly":[3],
	"wyrm":[3],
	"clock":[3],
	"crab":[3],
	"lyre":[3],
	"moth":[3],
}
const REQUIRES := {
	"barrier":["plating","barrage"],
	"regrowth":["plating","barrage"],
	"cannon_resist":["barrier","regrowth"],
	"wake_resist":["barrier","regrowth"],
	"ram_resist":["barrier","regrowth"],
	"etch_resist":["barrier","regrowth"],
	"laser_resist":["barrier","regrowth"],
	"veterancy":["escort"],
	"formation":["veterancy"],
	"nightmare":["formation"],
	"disrepair":["brownout"],
	"outage":["brownout"],
	"shortage":["brownout"],
	"confusion":["brownout"],
	"last_shield":["outage","confusion"],
	"suppression":["disrepair","confusion"],
	"grounded":["shortage","confusion"],
	"heat":["brownout"],
	"throttle":["brownout"],
	"shutdown":["throttle","confusion"],
	"scorch":["pursuit"],
	"cordon":["toll","pursuit"],
	"thermal":["thrust","heat"],
	"shrapnel":["barrage"],
	"legacy":["escort"],
	"rotation":["escort"],
	"reserves":["veterancy"],
	"remnant":["escort"],
	"ration":["shortage"],
	"drought":["shortage"],
	"blackout":["outage"],
	"drain":["outage"],
	"rust":["disrepair"],
	"wear":["brownout"],
	"backlash":["heat"],
	"cold":["plating"],
	"fragile":["barrage"],
	"cover":["escort"],
}
const RESISTS := ["cannon_resist","wake_resist","ram_resist","etch_resist","laser_resist"]
const ANY_OF := {"nightmare":RESISTS}
const BOSS := {"K":"kite","J":"jelly","D":"wyrm","O":"clock","A":"crab","R":"lyre","Y":"moth"}

static func any_parent(id: String,chosen: Dictionary) -> bool:
	for parent: String in ANY_OF[id]:
		if chosen.has(parent): return true
	return false

static func available(id: String, chosen: Dictionary) -> bool:
	if not COST.has(id) or not chosen.has_all(REQUIRES.get(id,[])): return false
	return not ANY_OF.has(id) or any_parent(id,chosen)

static func valid(chosen: Variant) -> bool:
	if chosen is not Dictionary: return false
	for id: Variant in chosen:
		if id is not String or not available(id,chosen): return false
		var tier: Variant = chosen[id]
		if tier is not int or tier<1 or tier>COST[id].size(): return false
	return true

# Switch tiers atomically. Only a removal can break dependants, and another
# live resistance can keep Nightmare active even if this one is removed.
static func toggle(chosen: Dictionary,id: String,tier: int) -> bool:
	if not available(id,chosen) or tier<1 or tier>COST[id].size(): return false
	if chosen.get(id)!=tier:
		chosen[id] = tier
		return true
	chosen.erase(id)
	var changed := true
	while changed:
		changed = false
		for other: String in chosen.keys():
			if not available(other,chosen):
				chosen.erase(other)
				changed = true
	return true

static func risk(chosen: Dictionary) -> int:
	var sum := 0
	for id: String in chosen: sum += int(COST[id][chosen[id]-1])
	return sum

static func tier_count() -> int:
	var count := 0
	for tiers: Array in COST.values(): count += tiers.size()
	return count

static func stamp(id: String,tier: int) -> String:
	return id+"/"+str(tier)

static func archive_clear(collection: Dictionary,chosen: Dictionary) -> int:
	var before := collection.size()
	for id: String in chosen: collection[stamp(id,chosen[id])] = true
	return collection.size()-before
