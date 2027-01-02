extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages


const Stats := preload("res://src/enemies/EnemyStats.gd")
const Ordeals := preload("Ordeals.gd")
const BOSS := [4,8,14,15]
const EXPEDITION_PERIOD := 4
enum Mode { STANDARD, SURVIVAL, AUTO, RUSH }
const ROUTES := [Msg.voyage_solo_voyage,Msg.voyage_expedition,Msg.voyage_autopilot,Msg.voyage_ace_trial]
var mode: int = Mode.STANDARD
enum { EASY, NORMAL, HARD }
const LEVELS := [Msg.voyage_easy,Msg.voyage_normal,Msg.voyage_hard]
const STRENGTH := [0.80,0.90,1.0]
const FREQUENCY := [0.70,0.85,1.0]
var difficulty := HARD

static func max_level(_kind: int) -> int:
	return HARD

static func wave_strength(level: int, _wave: int) -> float:
	return STRENGTH[level]

static func wave_damage(level: int, wave: int) -> float:
	return wave_strength(level,wave)

# Only space out attacks. Keep projectile speed, telegraphs and the
# duration of an active skill in sync with its original animation.
func interval(ticks: int) -> int:
	return roundi(ticks/FREQUENCY[difficulty])

const SIZES := [
	[],[1,2],[2,2],[2,3],[2],[3,3],[3,3],[3,4],[2],[4,4],[4,4],[4,4],[4,5],[5,5],[3],[4]]
const NAMES := ["",Msg.voyage_outriders,Msg.voyage_flank_attack,Msg.voyage_outer_guard,Msg.voyage_first_station,Msg.voyage_deep_corridor,Msg.voyage_warp_raid,Msg.voyage_allied_fleet,Msg.voyage_second_station,Msg.voyage_blockade,Msg.voyage_starfall_rift,Msg.voyage_elite_patrol,Msg.voyage_pincer_jump,Msg.voyage_last_guard,Msg.voyage_third_station,Msg.voyage_terminus]
# Waves 6–15 add 4% hull and 1.5% damage per step over the original curve.
# No field here depends on the player's equipment, health or stacks.
const HULL_CURVE := [0,1.0,1.12,1.29,1.72,2.46,2.6728,2.9808,3.584,4.1528,5.784,8.184,12.2752,17.622,28.5056,40.978]
const HIT_CURVE := [0,1.0,1.1,1.21,1.39,1.41,1.45145,1.4935,1.51525,1.59,1.66625,1.7985,1.9006,1.9712,2.2019,2.5415]
# Deep Space receives a single reward after each fight. Smooth out the
# post-four shop jump, then keep growing after six-piece effects unlock.
const EXPEDITION_HULL := [0,1.0,1.09,1.20,1.46,1.70,1.90,2.10,2.30,2.50,2.75,3.00,3.25,3.50,3.75,4.00]
const EXPEDITION_HIT := [0,1.0,1.06,1.15,1.26,1.29,1.31,1.33,1.35,1.39,1.44,1.51,1.60,1.69,1.80,1.92]
const ELITE_CHANCE := [0,0,0,0.035,0.05,0.07,0.09,0.11,0.13,0.16,0.18,0.21,0.24,0.27,0.32,0.36]
var groups := PackedStringArray()
var hull_scale := 1.0
var hit_scale := 1.0
var bonus_hull := 1.0
var bonus_damage := 1.0
var received := 1.0
var total := 0
var id := 0
var cooperative := false
var seat := 0
var core_hp := 0
var boss_hit := 0.0
var part_basis := 0
var bounty := 0
var extra := 0
var boss_key := ""
var enhanced := false
var expedition_offset := 0
var cleared := 0
var elite_chance := 0.0

# Give the two multi-part fights slightly less weight at the first stop.
# Only Deep Space Expedition continues past the scheduled fleet.
static func opening_boss(rng: RandomNumberGenerator) -> String:
	var pool := Stats.BOSSES.duplicate()
	pool.append_array(Stats.BOSSES)
	for key: String in Stats.BOSSES:
		if key not in ["D","O"]: pool.append(key)
	return pool[rng.randi_range(0,pool.size()-1)]

# Co-op uses this identity from the original dock roster through every
# relay. A later group can inherit the same slot, but never the same ID.
static func fleet_id(owner: int, batch: int, slot: int) -> int:
	return owner*100+batch*10+slot

static func draw_bosses(rng: RandomNumberGenerator) -> Array:
	var pool := Stats.BOSSES.duplicate()
	var result := [opening_boss(rng)]
	pool.erase(result[0])
	while result.size()<BOSS.size():
		result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result

func _scaling_wave() -> int:
	return BOSS[-1] if mode==Mode.RUSH else id

func campaign_damage() -> float:
	var wave := _scaling_wave()
	var base: float = EXPEDITION_HIT[wave] if mode==Mode.SURVIVAL else HIT_CURVE[wave]
	return base*wave_damage(difficulty,wave)*(1.0+0.10*cleared if expedition_offset else 1.0)

func _base_scales() -> void:
	var wave := _scaling_wave()
	var base: float = EXPEDITION_HULL[wave] if mode==Mode.SURVIVAL else HULL_CURVE[wave]
	hull_scale = base*wave_strength(difficulty,wave)
	hit_scale = campaign_damage()

func scaled(base: float) -> int:
	return maxi(1,roundi(base*hull_scale*bonus_hull))

func hp(k: String) -> int:
	if cooperative and k==boss_key: return core_hp
	return scaled(Stats.row(k)[Stats.HP])

func damage(k: String) -> float:
	var scale := boss_hit if k==boss_key and boss_hit>0 else hit_scale
	return Stats.row(k)[Stats.DAMAGE]*scale*bonus_damage

func strength(group: String) -> int:
	var result := 0
	for k in group: result += hp(k)
	return result

func _init(stage: int, rng: RandomNumberGenerator, head := "", burden: Ordeals=null, number := 0, kills := 0, lane: Dictionary = {},level := HARD, game_mode: int = Mode.STANDARD) -> void:
	id = stage
	mode = game_mode
	if mode==Mode.RUSH:
		# Keep the duel arena and shuffle independent of campaign spawns.
		# The first opponent is the normal final boss, including its crown.
		assert(head in Stats.BOSSES)
		difficulty = NORMAL
		boss_key = head
		enhanced = true
		_base_scales()
		hit_scale *= 1.0+0.10*kills
		hull_scale *= 1.0+0.30*(kills/Stats.BOSSES.size())
		groups.append(head)
		total = hp(head)
		return
	if not lane.is_empty():
		cooperative = true
		difficulty = clampi(lane.get("difficulty",HARD),EASY,HARD)
		seat = lane.seat
		boss_key = head
		enhanced = stage==15
		hull_scale = lane.hull
		hit_scale = lane.hit
		if enhanced: boss_hit = lane.get("boss_hit",0.0)
		core_hp = lane.cap
		part_basis = lane.basis
		bounty = lane.get("bounty",0)
		extra = lane.get("extra",0)
		groups = PackedStringArray(lane.groups)
		for group in groups: total += strength(group)
		return
	difficulty = clampi(level,EASY,max_level(mode))
	expedition_offset = number if mode==Mode.SURVIVAL else 0
	cleared = kills
	if burden:
		bonus_hull = burden.hull
		bonus_damage = burden.power
		received = burden.received
	_base_scales()
	elite_chance = ELITE_CHANCE[stage]
	if expedition_offset:
		# Scaling advances only after a boss dies. No hidden wave timer.
		hull_scale *= 1.0+0.18*kills+0.012*kills*kills
		elite_chance = minf(0.6,elite_chance+0.025*kills)
		if number%EXPEDITION_PERIOD==0:
			boss_key = Stats.BOSSES[rng.randi_range(0,Stats.BOSSES.size()-1)]
			enhanced = kills>=2
		else:
			groups.append(formation(rng.randi_range(4,6),rng))
	else:
		if stage in BOSS:
			if head in Stats.BOSSES: boss_key = head
			elif stage==BOSS[0]: boss_key = opening_boss(rng)
			else: boss_key = Stats.BOSSES[rng.randi_range(0,Stats.BOSSES.size()-1)]
			enhanced = stage==15
		var previous := ""
		for count: int in SIZES[stage]:
			var group := formation(count,rng)
			for attempt in 6:
				if group!=previous: break
				group = formation(count,rng)
			groups.append(group)
			previous = group
	if boss_key!="": groups.append(boss_key)
	for group in groups: total += strength(group)

func light_wings() -> bool:
	return not cooperative and mode in [Mode.STANDARD,Mode.AUTO]

func battle_groups() -> PackedStringArray:
	return groups

func formation(count: int, rng: RandomNumberGenerator) -> String:
	var normals := "SCV" if id==1 else ("SCBTLV" if id==2 else Stats.NORMAL)
	var elites := Stats.ELITE
	var result := ""
	var max_elites := 1 if id<8 else (2 if not expedition_offset else 3)
	var rare := 0
	for i in count:
		var elite := rare<max_elites and rng.randf()<elite_chance
		var pool := elites if elite else normals
		# The repair ship always has a partner. Avoid identical overlapping
		# telegraphs by drawing distinct roles within one formation.
		if count==1: pool = pool.replace("H","")
		if count==1 and elite: pool = pool.replace("r","")
		var k := pool[rng.randi_range(0,pool.length()-1)]
		if elite:
			rare += 1
			elites = elites.replace(k,"")
		else: normals = normals.replace(k,"")
		result += k
	return result
