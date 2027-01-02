extends RefCounted

# One simulation clock per encounter. No reference back to the scene, the
# source report or the sector survives a sortie.
const Zone := preload("ThreatZone.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
var picks: Dictionary
var frozen := 0
var stopped := false
var fire_ticks := 0
var idle_ticks := 0
var drive_ticks := 0
var blocked := 0
var hot := false
var lock_until := [0,0,0,0]
var history := PackedVector2Array()

func _init(selection: Dictionary) -> void:
	picks = selection

func tier(id: String) -> int:
	return picks.get(id,0)

# Apply the cooling ratio to both sustained venting and the recovery timeline
# after fitting modules but before restoring the fraction of the last lock.
func equip(ship: Variant) -> void:
	ship.ignition_disabled = picks.has("grounded")
	ship.refuel_scale = [1.0,.7,.4,0.0][tier("shortage")]
	ship.vent_scale = [1.0,.7,.4,.2][tier("heat")]
	if ship.vent_scale!=1.0:
		ship.lock_steps = ship.COOL_WAIT+ceili((ship.lock_steps-ship.COOL_WAIT)/float(ship.vent_scale)-.00001)

func enter(ship: Variant) -> void:
	ship.fuel *= 1.0-.5*tier("ration")
	hot = ship.energy<=0 or ship.locked
	if picks.has("pursuit"): history.resize(121)

func clock(ship: Variant) -> bool:
	stopped = frozen>0
	if stopped:
		frozen -= 1
		ship.shot = false
		ship.boosted = false
		ship.spent = 0.
		ship.fuel_spent = 0.
		ship.cooled = 0.
		ship.heat_waivers = 0
		ship.salvo.clear()
		ship.high_salvo.clear()
	return stopped

func advance(d: Variant,ship: Variant) -> void:
	var tick: int = d.battle
	if tick%60==0:
		match tier("drain"):
			1:
				if d.shield>d.pacts.shield*.5: d.shield = maxf(d.pacts.shield*.5,d.shield-d.pacts.shield*.03)
			2: d.shield = maxf(0,d.shield-d.pacts.shield*.05)
	if picks.has("rust") and tick%600==0:
		d.armor = maxf(0,d.armor-d.pacts.armor*.03*tier("rust"))
	if not history.is_empty():
		history[tick%121] = ship.pos
		if tick%360==0:
			var count := 3 if tier("pursuit")==2 else 1
			for i in count:
				var p := history[(tick-(count-1-i)*60)%121]
				# This telegraph advances on the same tick as the sample.
				_disk(d,"pursuit",p,120.,91+24*i,tier("scorch")*180)

func flight(ship: Variant,drive: Vector2,trigger: bool) -> void:
	if picks.has("wear"):
		if trigger and not ship.locked:
			idle_ticks = 0
			fire_ticks += 1
		else:
			idle_ticks += 1
			if idle_ticks>=60: fire_ticks = 0
		var loss := .1*tier("wear")*floori(maxi(0,fire_ticks-1)/60.)
		ship.fire_interval_scale /= 1.-minf(.5 if tier("wear")==1 else .8,loss)
	if picks.has("thrust"):
		drive_ticks = drive_ticks+1 if not drive.is_zero_approx() else 0
		var delay := 180-60*tier("thrust")
		if drive_ticks>delay and drive_ticks%60==0 and not ship.locked:
			ship.add_heat(10.*tier("thrust"),trigger)

func overheat(d: Variant,ship: Variant) -> void:
	if not picks.has("thermal"): return
	var overheated: bool = ship.energy<=0 or ship.locked
	if overheated and not hot and d.boss.core.hp>0:
		var axis: Vector2 = ship.heading if ship.vel.is_zero_approx() else ship.vel.normalized()
		var span: float = d.arena_size.length()
		for i in tier("thermal"):
			var z: Zone = d.zone("thermal",d.boss.core,Zone.Shape.RAIL,ship.pos-axis*span,ship.pos+axis*span,22.,60,60)
			z.independent = true
			axis = axis.orthogonal()
	hot = overheated

func _disk(d: Variant,tag: String,at: Vector2,radius: float,delay: int,residue := 0) -> void:
	var z: Zone = d.zone(tag,d.boss.core,Zone.Shape.DISK,at,at,radius,delay,1)
	z.independent = true
	if residue>0:
		var burn: Zone = d.zone("scorch",d.boss.core,Zone.Shape.DISK,at,at,radius,delay+1,residue)
		burn.independent = true
		burn.visible_from = delay
		burn.hurt_scale = .25
		burn.period = 30

func intercept(d: Variant,point: Vector2,cost: int) -> int:
	if picks.has("shrapnel") and d.boss.core.hp>0:
		blocked += 1
		if blocked>=(12 if tier("shrapnel")==1 else 6):
			blocked = 0
			_disk(d,"shrapnel",point,150.,60)
	match tier("fragile"):
		1: return cost*2
		2: return 2147483647
	return cost

# Test the two edges independently. For a corner crossing an unpaid edge
# reflects, while the other can still wrap and trigger the usual modules.
func crossing(d: Variant,ship: Variant,delta: Vector2) -> Vector2:
	var price := 15.*tier("toll")
	for axis in 2:
		if delta[axis]==0: continue
		var side := signf(delta[axis])
		var index := 2*axis+int(side>0)
		if d.battle<lock_until[index] or ship.fuel<price:
			ship.pos[axis] = side*(d.half_size[axis]-d.HIT_RADIUS)
			if ship.vel[axis]*side>0:
				ship.vel[axis] *= -1
				ship.rebound[axis] *= -1
			delta[axis] = 0
			continue
		ship.fuel -= price
		ship.fuel_spent += price
		if picks.has("cordon"):
			lock_until[index] = d.battle+(240 if tier("cordon")==1 else 360)
			if tier("cordon")==2: lock_until[index^1] = lock_until[index]
	return delta

func phase_end(d: Variant) -> void:
	match tier("embargo"):
		1: d.charge *= .5
		2:
			d.charge = 0.
			if d.pulse>0:
				d.pulse = 0
				d.sustaining_time = false
				d.cues.append("cool")
