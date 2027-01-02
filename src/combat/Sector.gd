extends "Duel.gd"


const Light := preload("res://src/enemies/LightWing.gd")
const Relay := preload("res://src/enemies/RelayWing.gd")
const Wing := preload("res://src/enemies/EliteWing.gd")
const Tactics := preload("res://src/enemies/FleetTactics.gd")

const Stats := preload("res://src/enemies/EnemyStats.gd")
const Shell := preload("ShellConductor.gd")
# World height relative to the opening sector. Keep the boss arenas and
# give the formations between them room to spread out.
const ZOOM := {
	4:1.25, 5:1.25, 6:1.25, 7:1.25, 8:1.25,
	9:1.30, 10:1.30, 11:1.30, 12:1.30, 13:1.30, 14:1.30,
	15:1.35
}
const Journal := preload("res://src/campaign/FlightLog.gd")
var ledger := Journal.new()
var audit: Journal.Audit
var fleet_rng := RandomNumberGenerator.new()
var reinforcement := 0
const REINFORCE_TICKS := 510
const ADD_CAP := 5
const MINE_ARM := 72
const WELL_BURST := MINE_ARM+42
const SHARD_SPREAD := 0.48
const MINE_DRAG := 0.969
const MINE_RADIUS := 30.0
const WELL_RANGE := 310.0
const WELL_PULL := 15.0
const BEAM_LOCK := 110
const BEAM_REACH := 4200.0
const BEAM_RADIUS := 8.0
var incoming: Array[Relay.Arrival] = []
var batch_id := 0
var relay := false
var relief: Relay
var defeated: Array[int] = []
var main_kills := 0
var shared_damage := 0

var ram_unit: Unit

func ram_damage(strike_scale := 1.0) -> float:
	return pacts.ram(shield,strike_scale,boss!=null and ram_unit==boss.core)

func ram_target(amount: float) -> bool:
	if not ram_unit: return false
	var side := -style.normal
	return hit_unit(ram_unit,ram_unit.p+side*ram_unit.radius,side,true,amount,Source.IMPACT)

func shock(at: Vector2, id: int) -> void:
	super.shock(at,id)
	for u in units:
		if u.hp>0 and u.get_instance_id()!=id and u.p.distance_to(at)<u.radius+125:
			var side := u.p.direction_to(at)
			hit_unit(u,u.p+side*u.radius,side,true,pacts.ram_base(shield)*0.35,Source.IMPACT,true)

func detonate(target: Unit, side: Vector2) -> void:
	var amount := pacts.trail*preload("TrailRules.gd").NOVA
	for u in units:
		if u.hp<=0: continue
		if u!=target and u.p.distance_to(target.p)>u.radius+175: continue
		var n := side if u==target else u.p.direction_to(target.p)
		hit_unit(u,u.p+n*u.radius,n,true,amount if u==target else amount*0.5,Source.TRAIL,true)

const Unit := preload("res://src/enemies/FleetUnit.gd")
const Zone := preload("ThreatZone.gd")
const Boss := preload("res://src/enemies/bosses/BossFlight.gd")
const BOSSES := {
	"K":preload("res://src/enemies/bosses/SunKite.gd"),
	"J":preload("res://src/enemies/bosses/Lantern.gd"),
	"D":preload("res://src/enemies/bosses/SkyWyrm.gd"),
	"O":preload("res://src/enemies/bosses/LastHour.gd"),
	"A":preload("res://src/enemies/bosses/ForgeCrab.gd"),
	"R":preload("res://src/enemies/bosses/StarLyre.gd"),
	"Y":preload("res://src/enemies/bosses/MirrorMoth.gd")
}
var boss: Boss
var secondary_break := false
var zones: Array[Zone] = []

const Trail := preload("DriftTrail.gd")
enum Path { STRAIGHT, ARC, WEAVE, IGNITE, BLOOM, SPIRAL, RETURN, HOUR }
const TRAIL_COST := {
	Path.STRAIGHT:TrailRules.ROW, Path.ARC:TrailRules.ARC, Path.WEAVE:TrailRules.WEAVE,
	Path.IGNITE:TrailRules.IGNITE, Path.BLOOM:TrailRules.BLOOM, Path.SPIRAL:TrailRules.SPIRAL,
	Path.RETURN:TrailRules.ARC, Path.HOUR:TrailRules.SPIRAL
}
var units: Array[Unit] = []
var level: int
var stream: Light
var formations := false
var waves: PackedStringArray
var wave := -1
var left := 0
var intro := 0
var time := 0
var battle := 0
# Actual hit point losses on the struck target, capped at its current health.
var dealt := [0,0,0,0,0,0]
var phase: int:
	get: return boss.phase if boss else 1
var total_hull: int
var shot: float
var picked: Unit
var explosions: Array[Dictionary] = []
# Visual provenance is captured at emission. Escorts keep their standard fire.
var salvo_motif := 0
var alerts := {}
var entry := 0
var half_size: Vector2

const Voyage := preload("res://src/campaign/Voyage.gd")
var voyage: Voyage
signal encountered(key: String)
signal target_destroyed(key: String, primary: bool)

func wing_salvos() -> bool:
	return stream!=null and stream.alternate_salvos

static func arena_scale(plan: Voyage) -> float:
	if not plan: return 1.
	# Later expedition waves share stage 15. Enlarge only on a fresh launch after
	# a boss, not between live batches. Cap the zoom for bullet visibility.
	if plan.expedition_offset>0: return 1.40+.05*mini(plan.cleared,2)
	return float(ZOOM.get(plan.id,1.))

func setup(plan: Voyage, campaign := false) -> void:
	# Standalone encounters and drills supply their own starting positions.
	formations = campaign
	voyage = plan
	single_hull = false
	level = plan.id
	_install_wave()

func _install_wave() -> void:
	waves = voyage.battle_groups()
	stream = null
	total_hull = voyage.total
	health = total_hull
	left = health
	wave = -1
	_next()

# Spawned parts always inherit the actual caster, even if another
# hull was updated last. Detached hazards outlive their caster.
func attachment(key: String, at: Vector2, caster: Unit, linked:=true) -> Unit:
	var shape := "linked_mine" if key=="mine" and linked else key
	var base: int = Stats.ATTACHMENTS[shape]
	var part := make(key,at,voyage.scaled(base) if voyage else base)
	part.attack = attack(caster)
	if linked: part.owner = caster
	return part

func attack(u: Unit) -> float:
	if u and u.attack>0: return u.attack
	return shot

func make(k: String, p: Vector2, hp: int, parent: Unit=null, offset:=Vector2.ZERO) -> Unit:
	var u := Unit.new()
	u.k = k
	u.radius = Stats.radius(k)
	u.p = p
	u.prev = p
	u.home = p
	u.cap = hp
	u.hp = hp
	u.parent = parent
	u.offset = offset
	u.attack = voyage.damage(k) if voyage and Stats.main_hull(k) else attack(parent)
	if trial: trial.install(u,battle)
	units.append(u)
	return u

func deploy(k: String, pos: Vector2, index: int) -> Unit:
	var hp := voyage.hp(k)
	if trial and k not in BOSSES:
		hp = roundi(hp*[1.,2.,2.5][trial.tier("veterancy")])
	var u := make(k,pos,hp)
	encountered.emit(k)
	shot = u.attack
	u.flank = -1 if (index+wave)%2 else 1
	# Relay ships have already entered at staggered intervals. Keep the
	# normal first salvo spacing without delaying the rear ranks twice.
	u.cd = 80+index*(29-Relay.GAP if relay else 29)+(78 if k in ["L","E"] else 0)
	if k=="N": u.cd = 218+(0 if relay else index*9)
	u.cd = voyage.interval(u.cd)
	if relief and not relay:
		# A personal batch retains its original opening salvo schedule.
		# Time spent flying in after the first landing has already elapsed.
		# Even the last bounty nautilus must still get its load cue.
		u.cd = maxi(Shell.LOAD+1 if k=="N" else 1,u.cd-battle)
	u.seq = index%2 if k=="S" else 0
	if k in BOSSES:
		boss = BOSSES[k].new()
		boss.start(self,u)
	elif k in ["M","g"]:
		for a in 2:
			var off := Vector2(-9,75*(-1 if a%2 else 1))
			var part_hp := roundi(hp*Stats.POD_SHARE[k])
			make("pod",u.p+off,part_hp,u,off)
			u.hp -= part_hp
		u.cap = u.hp
		if trial: trial.install(u,battle)
	return u

func _next() -> void:
	wave += 1
	batch_id += 1
	intro = 52 if voyage.expedition_offset and voyage.boss_key=="" else 72
	battle = 0
	boss = null
	mirror = false
	zones.clear()
	ram_unit = null
	_pushing = null
	_pin_steps = 0
	_yielding = null
	units.clear()
	active.clear()
	incoming.clear()
	reinforcement = 116
	half_size = arena_size/2
	var team := waves[wave]
	relief = null
	stream = null
	if formations and voyage.light_wings() and team[0] not in BOSSES:
		stream = Light.new(team,self)
		shot = voyage.damage(team[0])
		sentry = stream.marker
		old_sentry = sentry
		return
	# Every other campaign batch uses the same staggered approach without
	# adding light escorts. Only co-op hulls carry a cross-field identity.
	if (formations or voyage.cooperative) and team[0] not in BOSSES:
		relief = Relay.new()
		for i in team.length():
			var uid := Voyage.fleet_id(voyage.seat,wave,i) if voyage.cooperative else 0
			var prize := voyage.bounty if wave==1 and i>=team.length()-voyage.extra else 0
			relief.waiting.append([uid,team[i],prize,i])
		shot = voyage.damage(team[0])
		return
	left -= voyage.strength(team)
	for i in team.length():
		var k := team[i]
		var pos := Vector2(0.59 if i<2 else -0.67,0.49 if i%2 else -0.49)
		if team.length()==1: pos.y = 0
		if team.length()>=5:
			var right := i<3
			var row := i if right else i-3
			var y := (row-1)*0.59 if right or team.length()==6 else (row-0.5)*0.92
			pos = Vector2((0.68 if right else -0.68)*(1 if wave%2==0 else -1),y)
		if wave%2: pos.y *= -1
		if k in BOSSES: pos = Vector2(0.18,0)
		deploy(k,pos*half_size,i)
	sentry = units[0].p
	old_sentry = sentry
	shot = units[0].attack

# Wave groups contain the actual ship roster, not detachable parts or
# summoned hazards. Include squads that have not yet entered the field.
func outstanding() -> int:
	var n := escorts()
	if stream: n += stream.remaining()
	if relief: n += relief.reserves+relief.flights.size()+relief.waiting.size()
	for j in range(wave+1,waves.size()): n += waves[j].length()
	return n

func escorts() -> int:
	var count := 0
	for u in units:
		if u.hp>0 and _main(u) and u.k not in BOSSES: count += 1
	return count

func reinforce(ship: Model) -> void:
	if not voyage.expedition_offset or not boss or boss.core.hp<=0: return
	if boss.transition>0: return
	reinforcement -= 1
	if reinforcement==60:
		var count := escorts()
		var slots := mini(2,ADD_CAP-count)
		if slots<=0:
			reinforcement = 180
			return
		var squad := voyage.formation(slots,fleet_rng)
		for i in slots:
			var best := -INF
			var point := Vector2.ZERO
			for j in 12:
				var q := Vector2.from_angle(j*TAU/12.0)*half_size*0.79
				var dist := minf(q.distance_to(ship.pos),q.distance_to(boss.core.p))
				for flight in incoming: dist = minf(dist,q.distance_to(flight.destination))
				for other in units:
					if _main(other): dist = minf(dist,q.distance_to(other.p))
				if dist>best:
					best = dist
					point = q
			incoming.append(Relay.reinforcement(squad[i],i,point,half_size))
		cue_at("warn",incoming[0].destination)
		return
	for i in range(incoming.size()-1,-1,-1):
		var flight := incoming[i]
		flight.elapsed += 1
		if flight.elapsed<Light.FLIGHT:
			if flight.elapsed>=0: flight.pose(flight.elapsed)
			continue
		incoming.remove_at(i)
		var start := units.size()
		var u := deploy(flight.entering[0].k,flight.destination,flight.slot)
		for index in range(start,units.size()):
			units[index].entry_delay = 30
			units[index].guard = 30
			units[index].face = flight.direction
		total_hull += voyage.hp(u.k)
		style.effect.emit("warp",u.p,u.face)
		shot = boss.core.attack
	if reinforcement<=0: reinforcement = REINFORCE_TICKS

func live(k: String, owner: Unit=null) -> Array[Unit]:
	var result: Array[Unit] = []
	for u in units:
		if u.hp>0 and u.k==k and (not owner or owner==u.parent): result.append(u)
	return result

func _has_pod(carrier: Unit) -> bool:
	for u in units:
		if u.parent==carrier and u.hp>0 and u.k=="pod": return true
	return false

func _main(u: Unit) -> bool:
	return Stats.main_hull(u.k)

# The defensive pulse is neither a trail block nor a skill break.
# Keep physical zones, pending phase changes and damage-over-time clocks.
func blackout(origin: Vector2, ticks: int) -> void:
	var cleared := PackedVector2Array()
	for b in active:
		if b.remaining>0 and b.kind!=Kind.FIELD:
			b.remaining = 0
			if mods and cleared.size()<40: cleared.append(b.pos)
	if mods:
		mods.glow(origin,origin,"88decf",arena_size.length(),27,127)
		if cleared.size()>=24:
			mods.rays.back().contacts = cleared
			mods.rays.back().first = true
			mods.accent("tide_recall")
		else: mods.lab.audio.notify("vent",0.81)
	for u: Unit in units:
		if u.hp<=0 or u.entry_delay>0: continue
		if not _main(u) and not u.parent and not u.owner: continue
		u.stunned_until = time+ticks
		if mods and _main(u):
			mods.glow(u.p,u.p,"9befe5",u.radius, ticks,127)
			mods.rays.back().target = u

func entrance_step() -> void:
	intro -= 1
	if boss and intro==54: style.effect.emit("arrival_"+boss.core.k,boss.core.p,Vector2.LEFT)

func _advance_explosions() -> void:
	var write := 0
	for i in explosions.size():
		var burst := explosions[i]
		burst.life -= 1
		if burst.life<=0: continue
		if write!=i: explosions[write] = burst
		write += 1
	if write<explosions.size(): explosions.resize(write)

func begin(ship: Model, tick: int, activate: bool, _center := Vector2.ZERO, _half := Vector2.ZERO) -> void:
	_timers(ship,activate)
	time = tick
	alerts.clear()
	half_size = arena_size/2
	if not explosions.is_empty(): _advance_explosions()
	if stream and intro<=Light.FLIGHT: stream.step(self)
	if relief and intro<=Light.FLIGHT:
		# Land the leader on the last intro tick, never at the dock dissolve.
		relief.step(self,ship)
		if not relay and relief.waiting.is_empty() and relief.flights.is_empty():
			relief = null
	if intro>0:
		entrance_step()
		return
	if not relief or not relief.opening: battle += 1
	if trial:
		trial.advance(self,ship)
		trial.update_units(self)
	if audit: audit.step(boss)
	reinforce(ship)
	_advance_marks()
	steer_rounds(ship.pos)
	_advance_units(ship)
	if boss: shot = boss.core.attack
	advance_zones()

# Damage and steering can append units, but removals wait for resolve().
# Capture each pass's starting size so new arrivals only join the next pass.
func _advance_marks() -> void:
	for i in units.size():
		var victim := units[i]
		if victim.hp<=0: continue
		var ink := victim.etch
		var marks := ink.stacks
		var dot: float = ink.advance(pacts)
		if dot>0 and victim.guard<=0:
			var hp := victim.hp
			var shared_before := shared_damage+(boss.part_total if boss else 0)
			var clock: Variant = boss if victim.k=="O" and boss and boss.core==victim else null
			var pending: int = clock.pending if clock else 0
			apply_damage(victim,maxi(1,roundi(dot*(1.0+(mods.exposure(victim)-1.0)/pacts.mark_multiplier(marks) if mods else 1.0))),false,Source.DOT)
			if hp>victim.hp or shared_damage+(boss.part_total if boss else 0)>shared_before: ink.contact(marks)
			elif clock and clock.pending>pending: ink.contact(marks,true)

func _advance_units(ship: Model) -> void:
	for i in units.size():
		var u := units[i]
		if u.hp<=0: continue
		shot = u.attack
		u.prev = u.p
		u.entry_delay = maxi(0,u.entry_delay-1)
		u.flash = maxi(0,u.flash-1)
		u.guard = maxi(0,u.guard-1)
		u.trail_cd = maxi(0,u.trail_cd-1)
		u.exposed = maxi(0,u.exposed-1)
		u.disruption = maxi(0,u.disruption-1)
		u.recoil *= 0.78
		var boss_unit := boss!=null and (u==boss.core or u.owner==boss.core)
		if u.stunned_until>=time:
			if not boss_unit or not boss.transition: continue
			u.stunned_until = -1
		u.age += 1
		if boss_unit:
			salvo_motif = Stats.BOSSES.find(boss.core.k)+1
			if u==boss.core: boss.step(self,ship)
			else: boss.part(self,u,ship)
			salvo_motif = 0
		elif u.k in Light.TYPES: Light.steer(u,ship,half_size)
		elif u.k in Wing.TYPES: Wing.steer(self,u,ship)
		elif u.k in ["mirror","buoy"]: Wing.part(self,u,ship)
		elif _main(u): pilot(u,ship)
		elif u.parent: u.p = u.parent.p+u.offset
		elif u.k=="mote": Shell.orbit(self,u)
		elif u.k=="knot":
			if not u.owner or u.owner.hp<=0 or u.age>=157: u.hp = 0
		else: hazard(u,ship)

func advance_zones() -> void:
	# Lock age before collision so the renderer sees the same width, pose
	# and activation tick as the ship. A newly cast skill starts at tick 1.
	for z in zones:
		z.advance()
		# A deployed string keeps its beat even while its caster is stunned.
		if z.age==z.windup and not z.rail_cue.is_empty() and not z.expired():
			cue_at(z.rail_cue,z.voice_position())

func move(u: Unit, goal: Vector2, speed: float) -> void:
	var edge := (half_size-Vector2.ONE*(u.radius+35)).max(Vector2.ONE*50)
	u.p = u.p.move_toward(goal.clamp(-edge,edge),speed/60.0)

# Evaluate a few reachable flanks. Never target the invisible side of a seam.
func flank_point(u: Unit, ship: Model, radius: float) -> Vector2:
	var edge := half_size-Vector2.ONE*(u.radius+80)
	var best := -INF
	var goal := u.p
	var center := ship.pos+ship.vel.limit_length(680)*0.32
	for i in 12:
		var axis := Vector2.from_angle(i*TAU/12.0)
		var trial := (center+axis*radius).clamp(-edge,edge)
		var score := -absf(trial.distance_to(ship.pos)-radius)
		score += 0.32*minf(850,trial.distance_to(u.p))
		score += 175*axis.dot(ship.heading.orthogonal())*u.flank
		for other in units:
			if other==u or not _main(other): continue
			score -= maxf(0,450-other.p.distance_to(trial))
			score -= 160*maxf(0,axis.dot(ship.pos.direction_to(other.p)))
		if score>best:
			best = score
			goal = trial
	return goal

func interval(ticks: int) -> int:
	return voyage.interval(ticks) if voyage else ticks

# Tenders do not use the common firing cycle. Keep the defensive pair
# on the original 25-tick offset at every difficulty.
func tender_delay(u: Unit) -> int:
	var period := interval(178)
	return period-u.age%period-25

func cycle(k: String) -> int:
	return interval(Stats.row(k)[Stats.INTERVAL])

static func heading_to_pilot(k: String, origin: Vector2, ship: Model, half: Vector2) -> Vector2:
	if k in ["S","C","V","T","L"]:
		var lead := 0.24 if k=="C" else (0.32 if k=="L" else 0.16)
		var prediction := ship.pos+ship.vel.limit_length(1150)*lead
		return origin.direction_to(prediction.clamp(-half,half))
	return origin.direction_to(ship.pos)

func pilot(u: Unit, ship: Model) -> void:
	var k := u.k
	var t := u.age/60.0
	var dir := heading_to_pilot(k,u.p,ship,half_size)
	u.cd -= 1
	if k=="B":
		u.face = u.face.rotated(clampf(u.face.angle_to(dir),-0.013,0.013)) if u.cd>=LOCK else u.face
	elif u.cd>=LOCK and not (k=="L" and u.cd<BEAM_LOCK) and not (k=="V" and (u.cd<=48 or u.ray>0)): u.face = dir
	if k=="H":
		if u.disruption>0:
			u.link = null
			move(u,u.p+dir.orthogonal()*u.flank*220,210)
			return
		var chosen: Unit
		var best := -INF
		for ally in units:
			if ally.hp<=0 or not _main(ally) or ally.k=="H" or ally.k in BOSSES: continue
			var value := (1-ally.hp/float(ally.cap))*3.0-u.p.distance_to(ally.p)/1400.0
			if ally.k=="B": value += 0.52
			if ally==u.link: value += 0.42
			if value>best:
				best = value
				chosen = ally
		if u.link!=chosen: u.load = 0
		u.link = chosen
		if u.link:
			var a: Unit = u.link
			# A rear station may fall outside the map. Slide around the guard
			# to the nearest clear station instead of stacking both hitboxes.
			var back := ship.pos.direction_to(a.p)
			var edge := half_size-Vector2.ONE*(u.radius+35)
			var goal := a.p+back*195
			for turn: float in [0.0,0.6,-0.6,1.2,-1.2,1.57,-1.57,2.1,-2.1,PI]:
				var trial := a.p+back.rotated(turn)*195
				if trial.abs().x<=edge.x and trial.abs().y<=edge.y:
					goal = trial
					break
			move(u,goal,285)
			var clearance := u.radius+a.radius+32
			if u.p.distance_to(a.p)<clearance:
				var side := a.p.direction_to(u.p)
				if side.is_zero_approx(): side = back.orthogonal()
				var away := (a.p+side*clearance).clamp(-edge,edge)
				if away.distance_to(a.p)<clearance-1: away = a.p+a.p.direction_to(goal)*clearance
				u.p = away.clamp(-edge,edge)
			if u.p.distance_to(a.p)<365:
				var segment := Geometry2D.get_closest_point_to_segment(ship.pos,u.p,a.p)
				if u.load>=3 or (segment.distance_to(ship.pos)<HIT_RADIUS and ship.vel.length()>285):
					disrupt(u,126)
					a.guard = 0
					a.exposed = 93
					u.link = null
				elif a.exposed==0:
					if u.age%30==0: a.hp = mini(a.cap,a.hp+ceili(a.cap*0.008))
					if u.age%300==135: a.guard = 35
		else:
			move(u,ship.pos-dir*450,165)
			var until := tender_delay(u)
			if until==54: cue_at("warn",u.p)
			if until==0:
				for j: int in [-1,1]: round_at(u.p,dir.rotated(j*0.44),475,Path.ARC,-j*0.0105)
		return
	if k=="C":
		if u.ray>0:
			u.ray -= 1
			move(u,u.p+u.lock*40,1170)
			if u.ray==0: u.exposed = 66
		elif u.seq>0 and u.cd>54:
			move(u,ship.pos-dir*465+dir.orthogonal()*u.flank*260,288)
	elif k=="B":
		if u.cd>54 and u.exposed==0:
			var goal := ship.pos-dir*400
			for ally in units:
				if ally.k=="H" and ally.hp>0 and ally.disruption==0:
					goal = ally.p+ally.p.direction_to(ship.pos)*207
					goal += dir.orthogonal()*u.flank*144
					break
			move(u,goal,133)
	elif k=="V":
		if u.cd==48:
			var intercept := ship.pos+ship.vel.limit_length(760)*0.46
			u.face = u.p.direction_to(intercept)
			if u.face.is_zero_approx(): u.face = -u.p.normalized()
		if u.ray>0:
			move(u,u.p+u.lock*48,1430)
			u.ray -= 1
			if u.ray==18:
				u.exit_point = u.p
				u.alarm = 104
			if u.ray==0:
				u.flank *= -1
				u.exposed = 54
		elif u.cd>54:
			if u.cd==mini(148,cycle(k)-1): u.home = flank_point(u,ship,630)
			move(u,u.home,396)
		if u.alarm>0:
			u.alarm -= 1
			if ship.pos.distance_to(u.exit_point)<98 and ship.vel.length()>260:
				ship.refuel(17)
				power(6)
				u.alarm = 0
				disrupt(u,85)
	elif k=="N":
		Shell.pilot(self,u,ship)
	elif k=="E":
		if u.cd==mini(232,cycle(k)-1): u.home = flank_point(u,ship,830)
		if u.cd>116: move(u,u.home,260)
		if u.cd==104: weave(u,ship,dir)
	elif k=="S":
		if u.cd==94: u.home = flank_point(u,ship,680)
		if u.cd>54 and u.cd<=94: move(u,u.home,500)
	elif k in ["M","g"]:
		move(u,Vector2(cos(t*0.47),sin(t*0.87))*half_size*0.58,245)
	elif k=="L":
		if u.cd==mini(265,cycle(k)-1): u.home = flank_point(u,ship,910)
		if u.cd>118: move(u,u.home,225)
	elif k=="T":
		if u.cd==mini(160,cycle(k)-1):
			u.exit_point = flank_point(u,ship,670)
			u.jump = 72
		if u.jump>0:
			u.jump -= 1
			if u.jump==0 and u.exit_point.distance_to(ship.pos)>260:
				style.effect.emit("warp",u.p,u.face)
				var departure := u.p
				u.p = u.exit_point
				u.prev = u.p
				Tactics.seam(self,u,departure)
				u.flank *= -1
				style.effect.emit("warp",u.p,-u.face)
			elif u.jump==0: disrupt(u,111)
	elif u.cd>54: move(u,u.home+Vector2(cos(t),sin(t))*145,130)
	if k=="L" and u.cd==BEAM_LOCK:
		var orb := attachment("orb",u.p+u.face*82,u,false)
		orb.v = u.face*164
		u.link = orb
	if k=="B" and u.load>=5 and u.cd>54 and u.exposed==0: u.cd = 54
	if u.disruption>0:
		u.cd = maxi(60,u.cd)
		return
	if k in ["M","g"] and not _has_pod(u):
		u.cd = 222
		return
	if u.cd==54: cue_at("laser" if k in ["L","E"] else "warn",u.p)
	if u.cd==21: cue_at("pin",u.p)
	if u.cd<=0:
		fire(u,ship)
		u.seq += 1
		u.cd = cycle(k)

func disrupt(u: Unit, ticks: int) -> void:
	if mods and u.disruption<=0:
		mods.growth.decode(u)
		if not secondary_break: mods.flight.break_skill()
	if voyage and u.disruption<=0:
		shield = minf(pacts.shield,shield+8)
	u.load = 0
	u.exposed = ticks
	u.disruption = ticks
	u.ray = 0
	style.record(Msg.sector_interrupt)
	style.effect.emit("sever",u.p,u.face)
	power(4)

func weave(u: Unit, ship: Model, dir: Vector2) -> void:
	u.load = 0
	var edge := half_size-Vector2.ONE*94
	var aim_at := (ship.pos+ship.vel.limit_length(700)*0.64).clamp(-edge,edge)
	var axis := dir.orthogonal() if u.seq%2==0 else ship.heading
	for side: int in [-1,1]:
		var post := (aim_at+axis*side*424).clamp(-edge,edge)
		if post.distance_to(u.p)<115: post = (post+dir*220).clamp(-edge,edge)
		var knot := attachment("knot",post,u)
		knot.solid = false
		knot.flank = side
		var line := zone("net",u,Zone.Shape.RAIL,u.p,post,12,104,43)
		line.anchor = knot
		var cross := zone("net",u,Zone.Shape.RAIL,post,aim_at,12,104,27)
		cross.anchor = knot
	cue_at("laser",u.p)

# Only update the next velocity. Duel still sweeps the actual segment against
# both shield and trail, including the frame in which a projectile accelerates.
# Pure trajectory step for live shots and short-range flight forecasts.
static func steered(b: Threat,age: int,speed: Vector2) -> Vector2:
	match b.pattern:
		Path.ARC,Path.SPIRAL:
			if age<75: return speed.rotated(b.curve)
		Path.RETURN:
			if age>22 and age<91: return speed.rotated(b.curve)
		Path.HOUR:
			if age==48: return Vector2.ZERO
			if age==94: return -b.departure*1.12
		Path.WEAVE:
			return speed.rotated(b.curve*cos(age*0.114))
		Path.IGNITE:
			if age>=42 and age<66: return speed.normalized()*(205+(age-41)*38)
		Path.BLOOM:
			if age==40: return speed.rotated(b.curve)*1.65
	return speed

# Finite lateral acceleration widens the turn as the motor speeds up.
# Steer in arena coordinates so a crossing never teleports the missile.
static func pursuit(speed: Vector2, delta: Vector2, age: int) -> Vector2:
	var magnitude := move_toward(speed.length(),840.0,9.0)
	if age<=10: return speed.normalized()*magnitude
	var limit := minf(0.065,34.0/magnitude)
	return speed.normalized().rotated(clampf(speed.angle_to(delta),-limit,limit))*magnitude

func steer_rounds(target := Vector2.ZERO) -> void:
	for b in active:
		if b.seeking:
			b.age += 1
			b.velocity = pursuit(b.velocity,target-b.pos,b.age)
			continue
		if b.pattern==Path.STRAIGHT: continue
		b.age += 1
		b.velocity = steered(b,b.age,b.velocity)

func round_at(p: Vector2, dir: Vector2, speed: float, path: int, turn:=0.0, damage_scale:=1.0) -> void:
	if not inside_arena(p,0): return
	var b := spawn(Kind.ROW,p,dir*speed,9,shot*0.78*damage_scale,254,false,TRAIL_COST[path])
	b.pattern = path
	b.motif = salvo_motif
	b.curve = turn

func petals(u: Unit, count: int) -> void:
	for i in count:
		var axis := Vector2.from_angle(u.spin+u.seq*0.71+i*TAU/count)
		for side: int in [-1,1]:
			round_at(u.p,axis.rotated(side*0.042),445,Path.BLOOM,side*0.44)

func bullet(p: Vector2, dir: Vector2, speed:=940.0) -> void:
	if inside_arena(p,0): spawn(Kind.DIRECT,p,dir*speed,10,shot,245)

func row_fire(p: Vector2, dir: Vector2, seq: int) -> void:
	var hole := 1 if seq%4==1 else -2
	for i in range(-6,7):
		if i==hole or i==hole+1: continue
		var at := p+dir.orthogonal()*i*64
		if inside_arena(at,0): spawn(Kind.ROW,at,dir*ROW_SPEED,8,shot*0.74,240)

func fire(u: Unit, ship: Model) -> void:
	cue_at("launch",u.p)
	u.recoil = 1.0
	u.lock = u.face
	var pos := u.p+u.face*u.radius
	match u.k:
		"S":
			if u.seq%2: row_fire(pos,u.face,u.seq)
			elif u.seq%4==2:
				for i in range(-2,3):
					round_at(pos+u.face.orthogonal()*i*103,u.face,710,Path.WEAVE,0.051*(-1 if i%2 else 1))
			elif u.seq>=4:
				for i in range(-2,3): round_at(pos,u.face.rotated(i*0.21),205,Path.IGNITE)
			else: bullet(pos,u.face,DIRECT_SPEED)
		"B":
			var n := 5 if u.load>=5 else 1
			if n==5 and wing_salvos():
				if inside_arena(pos,0):
					spawn(Kind.DIRECT,pos,u.face*735,18,shot*1.18,200)
					for i: int in [-2,-1,1,2]:
						round_at(pos,u.face.rotated(i*0.225),660,Path.STRAIGHT)
			else:
				for i in range(-n,n+1):
					if n==5: round_at(pos,u.face.rotated(i*0.18),205,Path.IGNITE)
					else: bullet(pos,u.face.rotated(i*0.145),770)
			if n==5:
				u.exposed = 124
				style.effect.emit("sever",u.p,u.face)
			u.load = 0
		"C":
			u.ray = 49
			for side: int in [-1,1]: round_at(pos,u.face.rotated(side*0.58),545,Path.ARC,-side*0.017)
		"V":
			u.ray = 34
			if inside_arena(pos,-10) and not u.face.is_zero_approx():
				for side: int in [0,-1,1]:
					var axis := u.face.rotated(side*0.68)
					var missile := spawn(Kind.DIRECT,pos,axis*315,10,shot*0.72,360,false,TrailRules.SEEKER)
					missile.seeking = true
		"N": Shell.release(self,u)
		"E":
			for post in live("knot"):
				if post.owner!=u: continue
				for i in 6:
					var v := Vector2.from_angle(TAU*i/6)
					round_at(post.p,v,268,Path.BLOOM,post.flank*0.48)
		"M","g":
			var pods := live("pod",u)
			if u.k=="M" and pods.size()==2 and u.seq%2==0:
				Tactics.chain(self,u,ship,pods)
				return
			for part in pods:
				var m := attachment("well" if u.k=="g" else "mine",part.p,u,false)
				m.v = (ship.pos+ship.vel.limit_length(900)*0.42-part.p).limit_length(720)+part.offset*2
		"T": spawn(Kind.DIRECT,pos,u.face*415,35,shot*0.22,450,true)
		"L":
			var b := spawn(Kind.FIELD,u.p,Vector2.ZERO,BEAM_RADIUS,shot,75,true)
			b.end = u.p+u.face*BEAM_REACH
			if u.link and u.link.hp>0:
				for i in 4:
					for j: int in [-1,0,1]: bullet(u.link.p,u.face.rotated(i*PI/2+j*0.16),685)
				u.link.hp = 0
			u.link = null

func cue_at(key: String, at: Vector2) -> void:
	alerts[cues.size()] = at
	cues.append(key)

func zone(key: String, caster: Unit, shape: int, a: Vector2, b: Vector2, width: float, delay: int, duration: int) -> Zone:
	var z := Zone.new(key,caster,shape,a,b,width,delay,duration)
	zones.append(z)
	return z

func resolve_zones(ship: Model, start := ship.pos) -> void:
	for i in range(zones.size()-1,-1,-1):
		var z := zones[i]
		if z.expired():
			zones.remove_at(i)
			continue
		if z.period>0 and (z.age-z.windup+1)%z.period!=0: continue
		if z.crosses(start,ship.pos,HIT_RADIUS):
			var bare := audit!=null and shield<=0
			var edge := bare and not z.crosses(start,ship.pos,Journal.Audit.INNER_RADIUS)
			var prior := taken
			z.spent = z.period==0
			if z.plate: z.plate.spent = true
			# Residual heat has its own pulse clock. It must not create a
			# grace period that masks another patch six frames later.
			var previous_guard := protected_ticks
			hurt(attack(z.owner)*z.hurt_scale,Kind.FIELD,z.closest(ship.pos)-ship.pos)
			if z.period>0: protected_ticks = previous_guard
			if trial and not z.independent and z.owner and (z.owner==boss.core or z.owner.owner==boss.core):
				trial.stolen(self)
			if bare and taken>prior: audit.field(z.passage,edge)
	if boss and boss.core.hp>0 and boss.core.stunned_until<time: boss.collide(self,ship,start)

func hazard(u: Unit, ship: Model) -> void:
	if Tactics.deploy(u): return
	u.p += u.v/60
	if not inside_arena(u.p,u.radius):
		u.hp = 0
		return
	if u.k=="orb":
		if u.age>115: u.hp = 0
		return
	u.v *= MINE_DRAG
	if u.age>540:
		u.hp = 0
		return
	if u.age<MINE_ARM: return
	var delta := u.p-ship.pos
	if u.k=="well":
		if delta.length()<WELL_RANGE: ship.vel += delta.normalized()*WELL_PULL
		if wing_salvos() and u.age==MINE_ARM:
			u.lock = -delta.normalized() if not delta.is_zero_approx() else Vector2.RIGHT
			cue_at("pin",u.p)
		if wing_salvos() and u.age==WELL_BURST:
			for i in range(-1,2):
				spawn(Kind.ROW,u.p,u.lock.rotated(i*SHARD_SPREAD)*465,9,shot*0.78,54)
	if delta.length()<HIT_RADIUS+MINE_RADIUS:
		hurt(attack(u)*1.2,Kind.RUSH,delta)
		kill(u,true)

func reflect(ship: Model) -> void:
	for i in 2:
		var edge := half_size[i]-HIT_RADIUS
		if absf(ship.pos[i])>edge:
			var side := signf(ship.pos[i])
			ship.pos[i] = side*edge
			if ship.vel[i]*side>0:
				ship.vel[i] *= -1
				# The next step subtracts the residual collision impulse to
				# integrate thrust. Mirror it in the same frame as the velocity.
				ship.rebound[i] *= -1

func trace(start: Vector2, end: Vector2) -> float:
	picked = null
	var first := INF
	if intro>0: return first
	var step := end-start
	for u in units:
		if u.hp<=0 or not u.vulnerable: continue
		var prev := u.prev
		var offset := start-prev
		var motion := step-(u.p-prev)
		var radius := u.radius+3
		var pad := radius+SWEEP_MARGIN
		if absf(offset.x)>pad+absf(motion.x) or absf(offset.y)>pad+absf(motion.y): continue
		var at := contact(offset,motion,radius)
		if at<first:
			picked = u
			first = at
			if at==0.0: break
	return first

func burn(trail: Trail) -> void:
	if intro>0 or trail.clouds.is_empty(): return
	if boss and boss.transition>0:
		var duration := boss.transition_ticks()
		trail.displace(boss.core.p,boss.core.radius,duration-boss.transition,duration)
	var bounded := units.size()>=4 and trail.clouds.size()>=3
	var bounds := Rect2()
	for u in units:
		if u.hp<=0 or not u.vulnerable or u.trail_cd>0: continue
		if boss and boss.transition>0 and (u==boss.core or u.owner==boss.core): continue
		if bounded:
			# Most overlapping hulls share a cooldown. Build the envelope
			# only when a hull actually needs a damage query this tick.
			if not bounds.has_area():
				bounds = trail.damage_bounds()
				if not bounds.has_area(): return
			if not bounds.grow(u.radius).has_point(u.p): continue
		var found := trail.covered(u.p,u.radius)
		if found.is_empty(): continue
		var c := found[0]
		var normal := u.p.direction_to(c.center)
		if hit_unit(u,u.p+normal*u.radius,normal,true,pacts.trail*trail.stacked(found),Source.TRAIL):
			for cloud in found: trail.on_damage(cloud)
			if mods:
				mods.wake_hit(u,u.etch.stacks)
				for cloud in found:
					if cloud.segment.drifted: mods.terminal.trail_contact(cloud.segment.id,u.p,u)
			if ignition(u.scorch,u.p,normal): detonate(u,normal)
		u.trail_cd = TrailRules.HIT_INTERVAL

func hurt(amount: float, kind: int, direction: Vector2) -> bool:
	var old := shield
	var old_armor := armor
	var prior := taken
	var outer: float = mods.outer if trial and mods and mods.now<mods.until else 0.
	if trial and craft and craft.locked: amount *= [1.,1.5,2.5][trial.tier("backlash")]
	var success := super.hurt(amount,kind,direction)
	if trial:
		# A loss on the outer shield counts. Immunity and deferred damage
		# do not. Leave the normal hull / shield hit statistics untouched.
		trial.lost_on_hit = taken>prior or (outer>0. and mods.outer<outer)
		if kind==Kind.CONTACT and ram_unit and (ram_unit==boss.core or ram_unit.owner==boss.core):
			trial.stolen(self)
	if success: ledger.loss(old+old_armor-shield-armor)
	if audit and success:
		audit.row.enemy_shield += maxf(0,old-shield)
		audit.row.enemy_armor += maxf(0,old_armor-armor)
	if success and mods: mods.hurt(old,shield,ram_unit if kind==Kind.CONTACT and (ram_ok or not pacts.active(Pacts.RAM)) else null,ramming,direction)
	return success

func kill(u: Unit, derived := false) -> void:
	if u.dead: return
	if trial:
		if u.trial.protected and u.hp>0: return
		if trial.hold(self,u,derived): return
		if u==boss.core: trial.withdraw(self)
		else: trial.escort_lost(self,u)
	var previous := secondary_break
	secondary_break = previous or derived
	_destroy(u,secondary_break)
	secondary_break = previous

func _break_fx(u: Unit, light: bool) -> void:
	var blast := {"p":u.p,"r":u.radius,"life":18 if light else 31}
	if light: blast.axis = u.face
	if u.etch.stacks or u.etch.pulse: blast.etched = u.etch.axis
	explosions.append(blast)

func _destroy(u: Unit,derived: bool) -> void:
	u.dead = true
	if u.k in Light.TYPES:
		u.hp = 0
		_break_fx(u,true)
		return
	if not boss and _main(u): main_kills += 1
	if u.fleet_id>0: defeated.append(u.fleet_id)
	if boss and u==boss.core: target_destroyed.emit(u.k,true)
	elif u.k in Stats.ELITE: target_destroyed.emit(u.k,false)
	if mods:
		mods.growth.decode(u)
		if _main(u): mods.hull.repair()
	u.hp = 0
	if mods and not derived and (u.parent or u.owner): mods.flight.break_skill()
	if u.k=="mine" and u.seq==1 and u.owner and u.owner.hp>0:
		disrupt(u.owner,72)
	if u.k=="orb":
		for caster in units:
			if caster.k=="L" and caster.hp>0 and caster.link==u:
				caster.link = null
				caster.cd = interval(218)
				disrupt(caster,105)
	if u.k=="mote": Shell.lost(self,u)
	if u.k in ["mirror","buoy"]: Wing.sever(self,u)
	if u.k=="pod" and u.parent and u.parent.hp>0 and not _has_pod(u.parent):
		u.parent.exposed = 240
		style.effect.emit("sever",u.parent.p,u.face)
	if u.k=="knot" and u.owner and u.owner.hp>0:
		var weaver: Unit = u.owner
		weaver.exposed = 118
		weaver.load += 1
		if weaver.load>=2: disrupt(weaver,110)
	if boss and u.owner==boss.core: boss.destroyed(self,u)
	if boss and u==boss.core:
		ledger.bosses += 1
		incoming.clear()
		mirror = false
		zones.clear()
		active.clear()
		sentry = u.p
		# Snapshot the living joints before escort withdrawal clears them.
		style.effect.emit("collapse",u.p,u.face)
		if trial or (voyage and voyage.expedition_offset):
			# Escorts withdraw. No kills, damage credit or death triggers.
			for escort in units:
				if escort!=u:
					escort.hp = 0
					escort.dead = true
	elif _main(u) or u.parent:
		sentry = u.p
		style.effect.emit("crack",u.p,u.face)
	if u.k=="L" and u.link: u.link.hp = 0
	_break_fx(u,false)
	for part in units:
		if part.parent==u or part.owner==u: part.hp = 0
	if u.k=="C":
		for other in units:
			if other.k=="C" and other.hp>0 and other.p.distance_to(u.p)<325: kill(other,derived)

# Fractional resistance is conserved per target. Tiny rapid-fire hits cannot
# ignore a draft by rounding to one, or lose more than a point to rounding.
func adjusted(u: Unit, amount: int, source := -1, channel := "") -> int:
	if trial: return trial.scale(self,u,amount,source,channel)
	# A broken guard opens this unit only. Keep its pre-existing fractional
	# credit for the next armored hit without taxing or rounding exposed hits.
	if amount<=0 or not voyage or voyage.received==1 or u.exposed>0: return amount
	var value := amount*voyage.received+u.fraction
	var whole := floori(value+0.0000001)
	u.fraction = value-whole
	return whole

func apply_damage(u: Unit, amount: int, derived := false, source := -1, channel := "") -> void:
	if u.hp<=0: return
	amount = adjusted(u,amount,source,channel)
	if amount<=0: return
	var start := u.hp
	var pending := shared_damage+(boss.part_total if boss else 0)
	if u.k in Light.TYPES:
		# The escort's plating is part of its leader's budget. Credit
		# damage once, with no overflow or reward for a withdrawing craft.
		var lead := u.owner as Unit
		if lead.guard>0: return
		if trial: amount = trial.absorb(self,u,amount)
		var actual := mini(amount,mini(start,lead.hp))
		u.hp -= actual
		lead.hp -= actual
		if source>=0:
			ledger.damage(actual)
			dealt[source] += actual
		if u.hp<=0: kill(u,derived)
		if lead.hp<=0: kill(lead,derived)
		return
	if boss and (u==boss.core or u.owner==boss.core):
		var previous := secondary_break
		secondary_break = previous or derived
		boss.receive(self,u,amount)
		secondary_break = previous
	else:
		if trial: amount = trial.absorb(self,u,amount)
		u.hp -= amount
		if source>=0: ledger.damage(mini(start,amount))
		if u.hp<=0: kill(u,derived)
	if source>=0:
		var actual := clampi(start-u.hp+shared_damage+(boss.part_total if boss else 0)-pending,0,amount)
		dealt[source] += actual
		if audit and source==Source.TRAIL and boss and u==boss.core: audit.trail_contact(actual,derived)

func shield_side(u: Unit, point: Vector2, muzzle: Vector2) -> Vector2:
	# A straight shot may be inside a stationary cruiser when entry ends.
	# Recover the first crossing for the shield only, keeping the actual hit.
	if battle==0 and u.age==0 and u.prev==u.p and muzzle.is_finite():
		var at := contact(muzzle-u.p,point-muzzle,u.radius+3)
		if at>0 and at<=1: point = muzzle.lerp(point,at)
	return u.p.direction_to(point)

func hit_unit(u: Unit, point: Vector2, normal: Vector2, rapid: bool, base := Pacts.CANNON, kind := Source.MAIN,
		derived := false, extra := 0.0, imprint := false, muzzle := Vector2.INF, channel := "") -> bool:
	if u.hp<=0 or not u.vulnerable: return false
	var side := u.p.direction_to(point)
	var factor := 1.0
	if u.guard>0 or (u.k in Light.TYPES and u.owner.guard>0): factor = 0.0
	elif boss and (u==boss.core or u.owner==boss.core):
		factor = boss.resistance(u,kind,side,derived)
	if trial and trial.protected(u): factor = 0.
	if factor>0 and u.k=="B" and u.exposed==0 and shield_side(u,point,muzzle).dot(u.face)>0.28:
		factor *= 0.11
		u.load += 1
	if u.exposed>0: factor *= 1.42
	factor *= pacts.mark_multiplier(u.etch.stacks)+(mods.exposure(u)-1.0 if mods else 0.0)
	if u.k=="scale": factor *= 1.55 if u.weak else 0.7
	if u.k=="M" and _has_pod(u): factor *= 0.46
	var amount := roundi((amount_for(base,kind)+extra)*factor)
	if not imprint: u.flash = 6
	if kind!=Source.SIDE:
		var event := Strike.new()
		event.point = point
		event.normal = normal
		event.rapid = rapid
		event.amount = amount
		event.source = kind
		event.tone = "blocked" if factor<0.4 else ("weak" if factor>=1.3 else "hit")
		impacts.append(event)
		cues.append("hit")
	if amount<=0: return false
	if u.k=="H" and u.link and not derived and kind!=Source.SIDE: u.load += 1
	if (kind==Source.MAIN and pacts.active(Pacts.ETCH)) or (kind==Source.TRAIL and not derived and pacts.advanced(Pacts.ETCH)):
		var prior_marks := u.etch.stacks
		if mods and kind==Source.MAIN: mods.terminal.begin_etch(u,side)
		u.etch.apply(side,pacts.etch_limit())
		if mods:
			if prior_marks<pacts.etch_limit() and u.etch.stacks==pacts.etch_limit(): mods.accent("cut_latch")
			mods.growth.etched(u)
			mods.flight.spread(u)
	if not rapid and kind==Source.MAIN and u.k not in Light.TYPES and not (trial and trial.picks.has("throttle")):
		power(hit_charge())
	apply_damage(u,amount,derived,kind,"etch_resist" if imprint else channel)
	return true

func _retire_destroyed() -> void:
	# Keep collision order stable. Detached hazards survive without adding
	# to the hull budget, while linked parts count alongside their carrier.
	var total := left
	var write := 0
	for i in units.size():
		var u := units[i]
		if u.hp<=0: continue
		if _main(u) or u.parent: total += u.hp
		if write!=i: units[write] = u
		write += 1
	if write<units.size(): units.resize(write)
	health = total

# Only intersected hulls join the queue. Resolve from the front of the
# actual sweep, preserving deployment order for simultaneous contacts.
var _hulls: Array[Unit] = []
var _times: Array[float] = []
var _pushing: Unit
var _seam_push := false
const HULL_GAP := 0.01

func _contactable(u: Unit, breach: bool) -> bool:
	if u.hp<=0 or u.entry_delay>0 or (not _main(u) and not u.parent and not u.owner): return false
	# Floating objectives remain harmless outside an intentional ram.
	if not u.solid and not (breach and boss and u.owner==boss.core and u.vulnerable): return false
	if boss and (u==boss.core or u.owner==boss.core):
		if boss.transition>0 or boss.time==0 or (boss.exit_window>0 and not breach): return false
	return true

# If two moving hulls close over the rebound point, projecting onto one
# can push us inside the other. In that case use the nearer intersection
# of the two contact circles, on the side the pilot came from.
func _corner(pivot: Vector2, point: Vector2, u: Unit, reach: float) -> Vector2:
	var side := u.p.direction_to(point)
	if side.is_zero_approx(): side = ram_unit.p.direction_to(pivot)
	var edge := u.p+side*reach
	var radius_sq := ram_unit.p.distance_squared_to(pivot)
	if edge.distance_squared_to(ram_unit.p)>=radius_sq: return edge
	var axis := u.p-ram_unit.p
	var span := axis.length()
	if span<0.001: return pivot
	axis /= span
	var along := (radius_sq-reach*reach+span*span)/(2.0*span)
	var mid := ram_unit.p+axis*along
	var half := axis.orthogonal()*sqrt(maxf(0,radius_sq-along*along))
	return mid+half if (pivot-mid).dot(half)>=0 else mid-half

func _limit_rebound(ship: Model, start: Vector2, pivot: Vector2, breach: bool) -> void:
	# The return leg may run into a neighbour. Trim that leg instead of
	# paying for a second hit or letting the kick cross the opposite wall.
	for u in units:
		if u==ram_unit or not u.solid or u.wait_for_gap or u==_yielding or (breach and u.k in Light.TYPES): continue
		var reach := u.radius+HIT_RADIUS
		if ship.pos.distance_squared_to(u.p)>=reach*reach or not _contactable(u,breach): continue
		if pivot.distance_squared_to(u.p)<reach*reach:
			var edge := _corner(pivot,ship.pos,u,reach)
			# A hull already overlapping but absent from the incoming
			# queue was moving apart. A full projection could jump through
			# it. In that case just prevent a deeper return along its normal.
			var prior := start-u.prev
			if prior.length_squared()<reach*reach and not _hulls.has(u):
				var step := maxf(float(ship.tune.boost_speed)*Model.DT,u.p.distance_to(u.prev))
				var jump := start.distance_to(edge)>step and start.distance_to(ram_unit.prev)>=ram_unit.radius+HIT_RADIUS
				if jump or prior.dot(edge-u.p)<=0:
					var inward := -prior.normalized() if not prior.is_zero_approx() else pivot.direction_to(u.p)
					var into := (ship.pos-u.p-prior).dot(inward)
					if into<=0: continue
					ship.pos -= inward*into
					ship.clip_rebound(inward,ship.pos.direction_to(ram_unit.p))
					continue
			ship.pos = edge
		else:
			var delta := ship.pos-pivot
			var at := contact(pivot-u.p,delta,reach)
			if at>1: continue
			ship.pos = pivot+delta*at
		ship.clip_rebound(ship.pos.direction_to(u.p),ship.pos.direction_to(ram_unit.p))

# A moving formation can surround the pilot and clip both the initial
# rebound and new thrust. Slide out between opposed surfaces. If a third
# surface seals this exit, only a light escort can give way.
const SLIDE_STEPS := 12
var _pin_steps := 0
var _yielding: Unit

func _ease_pinch(ship: Model, held: int) -> void:
	var faces: Array[Unit] = []
	var anchor: Unit
	var nearest := INF
	for u in units:
		if u==_yielding or not u.solid or u.wait_for_gap: continue
		var gap := ship.pos.distance_to(u.p)-HIT_RADIUS-u.radius
		if gap>0.75 or not _contactable(u,false): continue
		faces.append(u)
		if u.k not in Light.TYPES and gap<nearest:
			anchor = u
			nearest = gap
	if faces.size()<2: return
	if not anchor: anchor = faces[0]
	var away := anchor.p.direction_to(ship.pos)
	var opposite: Unit
	var limit := -0.25
	for u in faces:
		var alignment := away.dot(u.p.direction_to(ship.pos))
		if alignment<limit:
			limit = alignment
			opposite = u
	if not opposite: return
	_pin_steps = held+1
	if _pin_steps<8: return
	var exit := (away+opposite.p.direction_to(ship.pos)).normalized()
	if exit.is_zero_approx():
		exit = away.orthogonal()
		if exit.dot(ship.thrust)<0: exit = -exit
	var speed := 2.0*HIT_RADIUS/((SLIDE_STEPS+1)*Model.DT)
	if not _yielding and opposite.k in Light.TYPES:
		# A third wing can be outside the skin yet seal the very first
		# step of the slide. Only check ahead once pressure is sustained.
		var next := ship.pos+exit*speed*Model.DT*((SLIDE_STEPS-1.0)/SLIDE_STEPS)
		for u in units:
			if u==anchor or u==opposite or not u.solid or u.wait_for_gap: continue
			if not _contactable(u,false): continue
			if next.distance_to(u.p)<HIT_RADIUS+u.radius and exit.dot(u.p.direction_to(ship.pos))<-0.05:
				_yielding = opposite
				exit = (away+u.p.direction_to(ship.pos)).normalized()
				if exit.is_zero_approx(): exit = away.orthogonal()
				break
	# Replace only the spent impulse. The next step already starts
	# decaying, so the slide covers just under one radius.
	ship.vel -= ship.rebound
	ship.rebound_left = SLIDE_STEPS
	ship.rebound = exit*speed
	ship.vel += ship.rebound
	_pin_steps = 0

func _resolve_hulls(ship: Model, start: Vector2) -> void:
	var held := _pin_steps
	_pin_steps = 0
	var previous := _pushing
	_pushing = null
	var rush := rushing(ship)
	var breach := rush and shield>0 and pacts.active(Pacts.RAM)
	var radius := contact_radius(rush)
	var motion := ship.pos-start
	if _yielding and (not _contactable(_yielding,false) or not units.has(_yielding)):
		_yielding = null
	if boss: sentry = boss.core.p
	for u in units:
		if not _contactable(u,breach): continue
		if not boss: sentry = u.p
		var offset := start-u.prev
		var reach := u.radius+radius
		if u.wait_for_gap:
			if offset.length_squared()<=reach*reach: continue
			u.wait_for_gap = false
		if u==_yielding:
			# A shielded dash still hits the escort through the normal pierce path.
			if not breach and offset.length_squared()<=reach*reach: continue
			_yielding = null
		var relative := motion-(u.p-u.prev)
		var at := contact(offset,relative,reach)
		if at>1: continue
		# Treat sub-pixel roundoff between matching displacements as
		# rest, but keep a deliberate point-blank interception.
		if at==0:
			var intercept := breach and (u.k in Light.TYPES or (motion.is_zero_approx() and u.p==u.prev))
			if not intercept and (offset.dot(relative)>=0 or relative.length_squared()<0.0000001): continue
		var j := _times.size()
		while j and _times[j-1]>at: j -= 1
		_times.insert(j,at)
		_hulls.insert(j,u)

	if _hulls.is_empty(): return
	for i in _hulls.size():
		var u := _hulls[i]
		if u.hp<=0: continue
		var at := _times[i]
		var center := u.at(at)
		var n := (start+motion*at).direction_to(center)
		if n.is_zero_approx(): n = ship.heading if ship.boost_dir.is_zero_approx() else ship.boost_dir
		var last_hull := ram_unit
		ram_unit = u
		contact_id = u.get_instance_id()
		ramming = rush
		# Light plating can be pierced up to the first solid contact.
		if breach and u.k in Light.TYPES:
			if style.now-int(style.targets.get(contact_id,-300))<24: continue
			style.targets[contact_id] = style.now
			hit_unit(u,u.p-n*u.radius,-n,true,pacts.ram_base(shield),Source.IMPACT,true)
			continue
		# Being carried by a fast hull is one contact. A sideways or
		# retreating ignition must not earn a return hit while escaping.
		var pressed := previous==u and (not ship.boosted or ship.boost_dir.dot(n)<=0)
		if pressed: ram_ok = false
		var accepted := not pressed and hurt(attack(u)*(1.25 if u.k=="C" else 0.55),Kind.CONTACT,n)
		if not accepted and not u.solid: continue
		# A fast deflection during a guard or a re-hit cooldown is still
		# physical. Reuse the quiet guard arc, never a damage or hitstop cue.
		if not accepted and armor>0 and not pressed and at>0 and (motion-(u.p-u.prev)).dot(n)>300.0*Model.DT:
			style.visual.emit("blocked",u.p-n*u.radius,-n)
		if accepted and (not breach or ram_ok) and u.k in ["C","V"]:
			u.ray = 0
			u.exposed = 45
		# Immunity and the impact cooldown suppress rewards and damage only.
		# A contacted hull still redirects the remaining part of this step.
		var clipped := pressed or (not accepted and ship.rebound_left>0)
		if not pressed:
			_seam_push = false
			# An occupied wrap exit can catch the kick from the opposite
			# hull. Sliding by less than the separation gap is one push.
			if clipped and last_hull and last_hull!=u and not mirror and arena_size!=Vector2.ZERO:
				var span := (u.p-last_hull.p).abs()
				_seam_push = span.x>arena_size.x*0.5 or span.y>arena_size.y*0.5
		if clipped:
			ship.clip_rebound(n)
		else:
			ship.rebound_from_hull(n,(u.p-u.prev)/Model.DT)
			if breach and not ram_ok and armor>0:
				style.open_redirect(ship)
		var tail := ship.vel*Model.DT*(1.0-at)
		var into := (tail-(u.p-center)).dot(n)
		tail -= n*maxf(0.0,into)
		if u.solid and (into>=0 or (_seam_push and into>=-HULL_GAP)): _pushing = u
		ship.pos = center-n*(u.radius+radius+HULL_GAP)+tail
		if units.size()>1: _limit_rebound(ship,start,u.p-n*(u.radius+radius),breach)
		if at==0 and start.distance_to(center)<u.radius+HIT_RADIUS:
			# A phase change can restore a large hull around the ship.
			# Let the kick finish the exit instead of teleporting to its rim.
			var step := maxf(float(ship.tune.boost_speed)*Model.DT,u.p.distance_to(u.prev))
			ship.pos = start.move_toward(ship.pos,step)
		if not breach and units.size()>1 and ship.vel.length_squared()<150.0*150.0:
			_ease_pinch(ship,held)
		break
	_hulls.clear()
	_times.clear()

func resolve(ship: Model, start: Vector2, trail_contact := Callable()) -> void:
	if intro==0:
		resolve_zones(ship,start)
		_resolve_hulls(ship,start)
		_retire_destroyed()
		if health==left and armor>0 and not finished and not relay and not relief and (not stream or stream.remaining()==0):
			if left>0: _next()
			elif voyage and not boss and not voyage.cooperative:
				active.clear()
	# Parent resolves projectiles, shields and final result. Fleet hulls are handled above.
	if audit: audit.start = start
	super.resolve(ship,start,trail_contact)

func _apply_contact(amount: float, source: int, normal: Vector2, victim: Threat) -> void:
	var before := taken
	var bare := audit!=null and shield<=0
	super._apply_contact(amount,source,normal,victim)
	if trial and victim and victim.motif==Stats.BOSSES.find("O")+1: trial.stolen(self)
	if bare and taken>before and victim and source in [Kind.DIRECT,Kind.ROW]:
		audit.shot(victim,craft.pos,Vector2.ZERO if mirror else arena_size)
	if victim and victim.radius==35 and taken>before: heat_hit = true

var heat_hit := false
func thermal(ship: Model,firing: bool) -> bool:
	if not heat_hit: return false
	heat_hit = false
	if ship.locked or pulse>0: return false
	ship.add_heat(25.0,firing)
	return ship.locked

func objective_ratio() -> float:
	if finished and armor>0: return 0
	return clampf(health/float(maxi(1,total_hull)),0,1)
