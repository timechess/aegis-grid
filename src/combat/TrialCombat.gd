extends "TrialFlight.gd"

const Damage := preload("res://src/rules/ShipStats.gd").Source
const Rules := preload("res://src/campaign/TrialRules.gd")
const TYPES := ["cannon_resist","cannon_resist","cannon_resist","wake_resist","etch_resist","ram_resist"]

class Defense:
	var shield := 0
	var limit := 0
	var reserve := 0
	var reserve_cap := 0
	var struck := -60
	var cracked := -60
	var last_hit := 0
	var last_hull := 0
	var restore := 0.
	var repair := 0.
	var squad := -1
	var protected := false
	var expires := 0
	var derived := false
	var base_attack := 0.
	var fury := 0

var squad := 0
var escorts := 0
var formation := ""
var reinforcements := 0
var exposed_at := 0
var survivors := ""
var withdrawing := false
var freeze_at := -60
var lost_on_hit := false

func install(u: Variant,tick: int) -> void:
	var s := Defense.new()
	s.limit = roundi(u.cap*.1*tier("barrier"))
	s.shield = s.limit
	s.last_hit = tick
	s.last_hull = tick
	u.trial = s

func deploy_group(d: Variant,previous: String) -> void:
	if not picks.has("escort"): return
	var rank := tier("escort")
	if rank!=3:
		for i in 3: formation += Stats.NORMAL[d.fleet_rng.randi_range(0,Stats.NORMAL.length()-1)]
	var elite := 0 if rank==1 else (1 if rank==2 else 3)
	for i in elite: formation += Stats.ELITE[d.fleet_rng.randi_range(0,Stats.ELITE.length()-1)]
	if tier("remnant")==1:
		var shield: Defense = d.boss.core.trial
		shield.reserve_cap = roundi(d.boss.core.cap*.05*previous.length())
		shield.reserve = shield.reserve_cap
	_deploy(d,formation+(previous if tier("remnant")==2 else ""))

func _deploy(d: Variant,ships: String) -> void:
	if escorts==0: exposed_at = d.battle
	var edge: Vector2 = (d.half_size-Vector2(194,174)).max(Vector2(140,100))
	var pilot: Vector2 = d.craft.pos if d.craft else Vector2(-300,0)
	for i in ships.length():
		# Space out a squad around the current arena. Reinforcements always
		# enter away from the pilot, including on a crowded inherited roster.
		var best := -INF
		var point := Vector2.ZERO
		for j in 16:
			var at := Vector2.from_angle((j+i*5+squad*3)*PI/8.+.23)*edge
			var gap := at.distance_squared_to(pilot)*.5
			for other: Variant in d.units:
				if other.hp>0: gap = minf(gap,at.distance_squared_to(other.p))
			if gap>best:
				best = gap
				point = at
		var u: Variant = d.deploy(ships[i],point,i)
		var state: Defense = u.trial
		state.squad = squad
		state.protected = picks.has("rotation") and i!=0
		state.base_attack = u.attack
		if squad>0: d.style.effect.emit("warp",point,u.face)
		escorts += 1
	squad += 1
	d.shot = d.boss.core.attack

func reserve_wave(d: Variant) -> void:
	if not picks.has("reserves") or withdrawing: return
	var thresholds := [.5] if tier("reserves")==1 else [.7,.3]
	while reinforcements<thresholds.size() and d.boss.core.hp<=d.boss.core.cap*thresholds[reinforcements]:
		reinforcements += 1
		_deploy(d,formation)

func withdraw(d: Variant) -> void:
	withdrawing = true
	if picks.has("remnant"):
		for u: Variant in d.units:
			if u.hp>0 and u.trial.squad>=0: survivors += u.k
	escorts = 0

func update_units(d: Variant) -> void:
	for u: Variant in d.units:
		if u.hp<=0: continue
		var s: Defense = u.trial
		if s.expires>0:
			if d.battle>=s.expires: d.kill(u,s.derived)
			continue
		if s.shield<s.limit and d.battle-s.last_hit>300:
			s.restore += u.cap*.01*tier("barrier")/60.
			var amount := floori(s.restore+1.e-8)
			s.shield = mini(s.limit,s.shield+amount)
			s.restore -= amount
		if picks.has("regrowth") and u.hp<u.cap and d.battle-s.last_hull>(600 if tier("regrowth")==1 else 300):
			s.repair += u.cap*.01/60.
			var amount := floori(s.repair+1.e-8)
			u.hp = mini(u.cap,u.hp+amount)
			s.repair -= amount

func protected(u: Variant) -> bool:
	if u.trial.expires or u.trial.protected: return true
	if u.parent and (u.parent.trial.expires or u.parent.trial.protected): return true
	if u.owner and u.owner.trial.squad>=0 and (u.owner.trial.expires or u.owner.trial.protected): return true
	return u.k=="scale" and picks.has("wyrm")

func covered(tick: int) -> bool:
	return escorts>0 and picks.has("cover") and tick-exposed_at>=120

func scale(d: Variant,u: Variant,amount: int,source: int,channel: String) -> int:
	if protected(u): return 0
	var factor := 1.
	if channel.is_empty() and source>=0: channel = TYPES[source]
	if not channel.is_empty(): factor *= 1.-.2*tier(channel)
	if source==Damage.MAIN and picks.has("cold") and d.craft and d.craft.heat<d.pacts.heat*.5:
		factor *= 1.-.4*tier("cold")
	if escorts>0 and (u==d.boss.core or u.owner==d.boss.core):
		factor *= [1.,.7,.5,.2][tier("formation")]
		if covered(d.battle): factor *= 1.-.4*tier("cover")
	var value: float = amount*factor+u.fraction
	var whole := floori(value+1.e-8)
	u.fraction = value-whole
	return whole

# Absorb damage once on its actual destination, including damage passed
# from a destructible boss part. Only hull damage delays armor repairs.
func absorb(d: Variant,u: Variant,amount: int) -> int:
	if amount<=0 or protected(u): return 0
	var s: Defense = u.trial
	s.last_hit = d.battle
	if s.squad>=0 or (u.parent and u.parent.trial.squad>=0) or (u.owner and u.owner.trial.squad>=0):
		exposed_at = d.battle
	var shielded := s.reserve+s.shield>0
	if shielded: s.struck = d.battle
	var spent := mini(amount,s.reserve)
	s.reserve -= spent
	amount -= spent
	spent = mini(amount,s.shield)
	s.shield -= spent
	amount -= spent
	if shielded and s.reserve+s.shield==0: s.cracked = d.battle
	if amount>0: s.last_hull = d.battle
	return amount

func hold(d: Variant,u: Variant,derived: bool) -> bool:
	if not picks.has("nightmare") or withdrawing: return false
	var s: Defense = u.trial
	if s.expires and d.battle>=s.expires: return false
	if not s.expires:
		s.expires = d.battle+300
		s.derived = derived
	u.hp = 1
	return true

func escort_lost(d: Variant,u: Variant) -> void:
	if withdrawing or u.trial.squad<0: return
	escorts -= 1
	exposed_at = d.battle
	var unlocked := false
	for other: Variant in d.units:
		var state: Defense = other.trial
		if other==u or other.hp<=0 or state.squad<0: continue
		if state.squad==u.trial.squad and not unlocked:
			state.protected = false
			unlocked = true
		if state.expires or not picks.has("legacy"): continue
		if tier("legacy")==1: other.hp = mini(other.cap,other.hp+roundi(other.cap*.3))
		else:
			other.hp = other.cap
			state.fury += 1
			other.attack = state.base_attack*(1.+.4*state.fury)
			for part: Variant in d.units:
				if part.parent==other or part.owner==other: part.attack = other.attack

func stolen(d: Variant) -> void:
	if lost_on_hit and picks.has("clock") and d.boss.core.k=="O":
		lost_on_hit = false
		freeze_at = d.battle
		frozen += 60
