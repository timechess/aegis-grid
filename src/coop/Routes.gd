extends "res://src/rules/DefenseClock.gd"

# All balance decisions that can affect another lane are made once by the room.
# Each port still owns its own stock, rolls and loadout.
const Voyage := preload("res://src/campaign/Voyage.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const Stock := preload("res://src/campaign/ShopStock.gd")
const DATA := Stock.DATA
const Beacon := preload("Beacon.gd")
const PROTOCOL := Beacon.PROTOCOL
const AUTO_PROTOCOL := Beacon.AUTO_PROTOCOL
const CAPACITY := Beacon.CAPACITY
const Relay := preload("res://src/enemies/RelayWing.gd")
const LIMIT := Relay.LIMIT
const PORT_MS := 90000
const PORT_WARN_MS := 10000
const PORT_LOCK_MS := 1000
const RELAY_MS := 120000
const APPROACH_MS := 4200
const DEPARTURE_MS := 3840
const FORMATION_TICKS := 72
const TURN_MS := {"module":10000,"bounty":20000}
const WAVE := Voyage.BOSS
const TIER := {4:3,8:5,14:6}
const CREW_HULL := 1.08
const CREW_DAMAGE := 1.03
# Absolute multiples of a solo finale at the selected difficulty.
# Lock them to the launch roster, independently of escorts and sockets.
const FINAL_HULL := {1:1.0,2:2.5,3:4.0,4:8.0}
const FINAL_DAMAGE := {1:1.0,2:1.2,3:1.5,4:2.0}
const GROUPS := Voyage.SIZES

static func shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var deck := items.duplicate()
	for j in range(deck.size()-1,0,-1):
		var k := rng.randi_range(0,j)
		var item: Variant = deck[j]
		deck[j] = deck[k]
		deck[k] = item
	return deck

static func lane_hull(wave: int, level: int) -> float:
	return Voyage.HULL_CURVE[wave]*Voyage.wave_strength(level,wave)*CREW_HULL

static func lane_damage(wave: int, level: int) -> float:
	return Voyage.HIT_CURVE[wave]*Voyage.wave_damage(level,wave)*CREW_DAMAGE

static func boss_hp(key: String, wave: int, count: int, level := Voyage.HARD) -> int:
	var scale: float = Voyage.HULL_CURVE[wave]*Voyage.wave_strength(level,wave)
	var basis := roundi(Stats.ROWS[key][Stats.HP]*scale)
	if wave==15 and FINAL_HULL.has(count): return roundi(basis*FINAL_HULL[count])
	return count*basis

static func final_damage(count: int,level: int) -> float:
	return Voyage.HIT_CURVE[15]*Voyage.wave_damage(level,15)*FINAL_DAMAGE[count]

static func ordinary_hp(key: String, wave: int, level := Voyage.HARD) -> int:
	return roundi(Stats.ROWS[key][Stats.HP]*lane_hull(wave,level))

# A relay transfers an approach (three fields) or a live ship (seven).
# Use the same hull bounds on a pilot report and on a complete handoff.
static func valid_wound(record: Variant, key: String, wave: int, level: int) -> bool:
	if record is not Array or record.size()!=7: return false
	for n: Variant in record:
		if n is not int or n < -100000 or n>100000: return false
	return record[0]>=1 and record[0]<=ordinary_hp(key,wave,level)

static func formation(wave: int, count: int, rng: RandomNumberGenerator) -> String:
	var normals := "SCV" if wave==1 else ("SCBTLV" if wave==2 else Stats.NORMAL)
	var elites := Stats.ELITE
	var allowed := 1 if wave<8 else 2
	var result := ""
	for i in count:
		var rare: bool = allowed>0 and rng.randf()<Voyage.ELITE_CHANCE[wave]
		var pool := elites if rare else normals
		var k := pool[rng.randi_range(0,pool.length()-1)]
		result += k
		if rare:
			allowed -= 1
			elites = elites.replace(k,"")
		else: normals = normals.replace(k,"")
	return result

static func route(wave: int, boss: String, bounty: String, rng: RandomNumberGenerator) -> Array:
	var result := []
	for count: int in GROUPS[wave]:
		var row := formation(wave,count,rng)
		for attempt in 6:
			if not result.has(row): break
			row = formation(wave,count,rng)
		result.append(row)
	if boss!="": result.append(boss)
	elif bounty!="": result[-1] += bounty
	return result

static func eligible_reward(n: int, rank: int, bans: Array) -> bool:
	if n not in DATA: return false
	var card: Dictionary = DATA[n]
	return card.tier==rank and not card.get("instant",false) and not card.get("stored",false) and Stock.blocked_by(n,bans).is_empty() and Stock.supported(n,bans)

static func modules(rank: int, bans: Array) -> Array:
	var choices := []
	for n: int in DATA:
		if eligible_reward(n,rank,bans): choices.append(n)
	return choices

static func restrictions(rng: RandomNumberGenerator) -> Array:
	# Public rewards must be usable by everyone, including a pilot with an empty hold.
	for attempt in 32:
		var bans := shuffled(range(6),rng).slice(0,Stock.MAJOR_BANS)+shuffled(Stock.DRAWABLE_MINORS,rng).slice(0,Stock.MINOR_BANS)
		var enough := true
		for tier: int in TIER.values():
			if modules(tier,bans).size()<6: enough = false
		if enough: return bans
	# Keep the 3+4 bans even if every draw was short of usable rewards.
	return [0,2,3,9,10,13,14]

# Support-only hulls can prolong a contract. The same decks define which
# contracts can be offered and which ones a replica can accept.
static var _bounty_decks := _build_bounty_decks()

static func _build_bounty_decks() -> Dictionary:
	var decks := {1:[],2:[],3:[]}
	for key: String in Stats.NORMAL.replace("H",""): decks[1].append(key)
	var elites := Stats.ELITE.replace("r","")
	for i in elites.length():
		decks[2].append(elites[i])
		for j in range(i+1,elites.length()): decks[3].append(elites[i]+elites[j])
	return decks

static func valid_bounty(card: Dictionary) -> bool:
	if card.get("amount") is not int or card.get("ships") is not String: return false
	return _bounty_decks.has(card.amount) and card.ships in _bounty_decks[card.amount]

static func bounties(rng: RandomNumberGenerator) -> Array:
	var values := [1,2,3]
	for i in 3: values.append(rng.randi_range(1,3))
	# Draw without replacement, including pairs in reversed order.
	var decks := _bounty_decks.duplicate(true)
	var result := []
	for amount: int in shuffled(values,rng):
		var deck: Array = decks[amount]
		var keys: String = deck.pop_at(rng.randi_range(0,deck.size()-1))
		result.append({"ships":keys,"amount":amount,"taken":0})
	return result
