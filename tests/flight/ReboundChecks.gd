extends "res://tests/fixtures/TestSuite.gd"
# All maneuvers below use real Ship.step, the input buffer, sweep and meter.
const Lab := preload("res://src/app/Game.gd")
const Model := Lab.Model
const D := Lab.Duel
const R := Vector2.RIGHT
const U := Vector2.UP
const Z := Vector2.ZERO
var lab := Lab.new()
var d: D
var ship: Model

func contact(side := 0.0, powered := true) -> void:
	lab.flow._start(6,false)
	d = lab.duel
	d.active.clear()
	d.shield = d.pacts.shield
	ship = lab.ship
	ship.pos = d.sentry-R*(D.BODY+D.RAM_RADIUS+4.0)
	ship.vel = R*720+U*side
	lab.advance(Z,R,false,R if powered else Z)
	check(d.ram_ok and d.style.redirect-d.style.now==36,"successful shielded impact opens exactly 36 steps")
	check(ship.rebound_left==Model.REBOUND_STEPS and ship.vel.x<0,"first impulse still bounces away")

func timing() -> void:
	for press: int in [1,4,8,17,36]:
		contact(310.0)
		var at := ship.pos
		var start := ship.fuel
		var drift := ship.drift_count
		var first := -1
		var before := 0.0
		for i in range(1,maxi(8,press)+1):
			before = at.x-ship.pos.x
			lab.advance(Z,U,false,U if i==press else Z)
			if ship.boosted and first<0: first = i
		check(first==maxi(press,8) and d.style.redirected,"re-press timing %d"%press)
		check(before>65,"no truncation of initial kick")
		check(ship.vel.is_equal_approx(U*ship.tune.boost_speed) and ship.heading==U,"full directional relaunch %d"%press)
		check(not ship.rebound_left and ship.rebound==Z and not ship.drift_ready and ship.drift_count==drift,"no residual reverse slide or accidental drift")
		check(ship.fuel<=start-Model.IGNITION+2 and ship.fuel>=start-Model.IGNITION-0.01 and d.style.redirect<0,"one ignition, normal price")
		for step in 23: lab.advance(Z,U,false,Z)
		check(d.style.counts["定向弹射"]==1 and not d.style.returning() and d.style.redirect<d.style.now,"a miss consumes the attempt")
		print("Redirect step ",press," -> ",first,", clear distance ",snappedf(before,0.1))
	contact()
	for i in 36: lab.advance(Z,U,false,Z,true)
	check(not ship.sustaining and not d.style.counts.has("定向弹射"),"holding Shift is not a new press")
	lab.advance(Z,U,false,U)
	check(ship.boosted and ship.vel.length()<500 and not d.style.redirected,"closed window is ordinary ignition")
	contact()
	lab.advance(Z,U,false,U)
	lab.set_halt(true)
	lab.set_halt(false)
	for i in 10: lab.advance(Z,U,false,Z)
	check(not ship.boosted and not d.style.counts.has("定向弹射"),"pause drops buffered input")
	contact()
	ship.fuel = 0
	for i in 9: lab.advance(Z,U,false,U if i==0 else Z)
	check(not ship.boosted and ship.rebound_left>0 and not d.style.counts.has("定向弹射"),"dry tank cannot bypass recoil")
	contact()
	lab.advance(Z,U,false,U)
	d.shield = 0
	d.safe_ticks = 0
	for i in 9: lab.advance(Z,U,false,Z)
	check(not d.style.counts.has("定向弹射"),"shield loss disarms queued launch")
	contact(0.0,false)
	check(not d.style.perfect,"ordinary impact grants control without a perfect bonus")

func repeat_hull() -> void:
	contact()
	var s := d.style
	check(is_equal_approx(s.impact_scale(1000,true,5,true),3.24),"precision, speed, drift and chain multiply")
	check(not s.repeat_contact and d.protected_ticks==24,"first hull grants the full exit guard")
	var hits := [snappedf(d.meter.sources[Lab.Pacts.Source.IMPACT],0.1)]
	for j in range(2,8):
		var prior := d.meter.sources[Lab.Pacts.Source.IMPACT]
		var last := s.last_ram
		var guard := d.protected_ticks
		# Isolate the seven-hit chain cap from the five-ignition tank.
		ship.fuel = 60
		var fuel := ship.fuel
		for tick in 24:
			lab.advance(Z,R,false,R if tick==2 else Z)
			if s.last_ram!=last: break
		var damage := d.meter.sources[Lab.Pacts.Source.IMPACT]-prior
		hits.append(snappedf(damage,0.1))
		check(s.last_ram>last and s.last_ram-last>=9 and s.last_ram-last<24,"deliberate return can hit same target before ordinary contact reset")
		check(s.repeat_contact and ship.fuel<=fuel-Model.IGNITION+0.01,"returning to the same hull costs fuel")
		check(d.protected_ticks==maxi(12,guard-(s.last_ram-last)),"returning grants a shorter guard without truncating the first")
		check(s.chain==mini(j,5) and s.peak_chain==mini(j,5),"chain grows and caps at five")
		check(damage>0 and damage<=d.pacts.ram(d.shield)*3.6+0.01,"bounded impact")
		check(ship.vel.x<0 and ship.rebound_left>0,"each hit re-arms the physical bounce")
	check(hits[1]>hits[0] and hits[2]>hits[1] and hits[3]>hits[2] and hits[4]>hits[3] and hits[4]==hits[5] and hits[5]==hits[6],"rising damage and stable cap")
	check(s.counts.get("定向弹射",0)==6 and s.counts.get("连续弹射",0)==6,"one new chain per re-press")
	for tick in 110: lab.advance(Z,R,false,Z)
	check(s.chain==0 and not s.returning(),"chain timeout")
	print("Same hull, seven impacts: ",hits)

func transfer() -> void:
	# Two moving hulls exercise the campaign's own sweep. Mark the first
	# with a normal hit, then turn ninety degrees toward its escort.
	for elite: bool in [false,true]:
		var r := Lab.Run.new()
		r.wave = 3
		r.voyage = Lab.Run.Voyage.new(3,r.fleet_rng)
		r.voyage.groups = PackedStringArray(["SS"])
		r.voyage.total = r.voyage.strength("SS")
		for i in 4: r.slots[i] = r.card([20,32,114,47][i],elite)
		r.rebuild()
		r.leave()
		lab.campaign = r
		lab.flow.launch(lab.campaign.voyage)
		lab.waiting = false
		var field := lab.sector
		field.setup(r.voyage) # Place both rebound targets before the sweep.
		field.intro = 0
		var first := field.units[0]
		var second := field.units[1]
		for u in field.units:
			u.cd = 300
			u.hp = 10000
			u.cap = u.hp
		ship = lab.ship
		ship.pos = Z
		ship.fuel = 50
		ship.vel = R*705
		first.p = R*(first.radius+D.RAM_RADIUS+5)
		first.prev = first.p
		second.p = U*180-R*100
		second.prev = second.p
		lab.advance(Z,R,false,R)
		var style := field.style
		check(not r.p.layers[Lab.Pacts.RAM],"47 skips departure and first contact")
		check(style.perfect and first.hp<first.cap and second.hp==second.cap,"first hull only")
		check(style.redirect-style.last_ram==style.RETURN_WINDOW,"precision ring keeps the standard rebound window")
		var expected := 50.0-Model.IGNITION*field.pacts.cost+(16 if elite else 10)
		check(is_equal_approx(ship.fuel,expected),"only the precision ring pays on contact")
		for tick in 7: lab.advance(Z,U,false,Z)
		var to := ship.pos.direction_to(second.p)
		var left := ship.fuel
		lab.advance(Z,to,false,to)
		check(style.redirected and ship.vel.normalized().is_equal_approx(to),"paid right-angle release in a fleet")
		check(is_equal_approx(ship.fuel,left-Model.IGNITION*field.pacts.cost),"no second refund on launch")
		for tick in 20:
			if second.hp<second.cap: break
			lab.advance(Z,to,false,Z)
		check(second.hp<second.cap and style.chain==2 and not style.repeat_contact,"transfer hit on moving escort")
		check(r.p.layers[Lab.Pacts.RAM]==(12 if elite else 6) and not r.p.layers[Lab.Pacts.SHARE],"47 grants only Vanguard stacks on the second impact")
		check(style.targets.size()==2 and field.protected_ticks==24 and ship.rebound_left>0,"new hull keeps guard, decay and fresh window")
		check(style.redirect>style.now,"another ignition is available")
		lab.flow.title()

func boundaries() -> void:
	contact()
	d.arena_size = Vector2(2240,1260)
	ship.pos.x = -d.arena_size.x*0.5+lab.Tuning.ENTRY+1
	var crossed := lab.crossings
	lab.advance(Z,-R,false,-R)
	if not lab.fixed: lab._wrap_player(true)
	var exit_edge := d.arena_size.x*0.5-lab.Tuning.EXIT
	check(lab.crossings==crossed+1 and ship.pos.x<=exit_edge and ship.pos.x>exit_edge-24,"a collision can rebound across a seam")
	for i in 7: lab.advance(Z,-R,false,Z)
	check(d.style.redirected and ship.vel.is_equal_approx(-R*ship.tune.boost_speed),"buffered aim survives seam crossing")
	var clock := Lab.Sector.new()
	clock.half_size = Vector2(1120,630)
	ship.pos = R*1120
	ship.vel = -R*980
	ship.rebound_from_hull(-R)
	clock.reflect(ship)
	check(ship.rebound.x<0 and ship.vel==ship.rebound,"clock boundary also mirrors decay vector")
	var last := ship.vel.length()
	for i in Model.REBOUND_STEPS:
		ship.step(Z,R,false,Z)
		check(ship.vel.length()<=last+0.001,"no phantom acceleration after mirror")
		last = ship.vel.length()
	check(last<0.01,"reflected kick decays completely")

func target_history() -> void:
	var style := D.new().style
	var pilot := Model.new()
	style.now = style.CHAIN_GAP*2-1
	style.targets[1] = style.now-style.CHAIN_GAP
	style.targets[2] = style.now-style.CHAIN_GAP+1
	style.targets[3] = style.now
	style.begin(pilot,Z)
	check(not style.targets.has(1) and style.targets.has(2),"expire old hulls strictly after the chain window")
	check(not style.can_hit(3) and style.can_hit(2),"pruning retains the separate short impact cooldown")
	for i in 10*style.CHAIN_GAP:
		style.targets[100+i] = style.now
		style.begin(pilot,Z)
	check(style.targets.size()<=style.CHAIN_GAP,"old impact ids do not accumulate across endless encounters")

func fleet(armed: bool) -> Lab.Sector:
	var field := Lab.Sector.new()
	field.single_hull = false
	field.shot = 16
	var build := Lab.Pacts.new()
	if armed: build.pieces[Lab.Pacts.RAM] = Lab.Pacts.FIRST[Lab.Pacts.RAM]
	build.compile_stats()
	field.equip(build)
	field.shield *= 0.5
	field.style.now = 100
	field.craft = Model.new()
	field.craft.equip(build)
	return field

func fly(field: Lab.Sector, drive := Z) -> void:
	var pilot := field.craft
	var pre := pilot.pos
	field._timers(pilot,false)
	field.style.begin(pilot,Z)
	pilot.step(drive,R,false,Z)
	field.style.move(pilot,false)
	field.resolve(pilot,pre)

func fleet_contacts() -> void:
	for kind: String in ["guard","passive","same","other","immune","blocked"]:
		var field := fleet(kind!="guard")
		var pilot := field.craft
		var u := field.make("V",Z,50000)
		u.ray = 17
		var s := field.style
		if kind in ["same","other"]:
			s.last_ram = 97
			s.targets[u.get_instance_id() if kind=="same" else 0] = 97
			s.chain = 2
		if kind=="immune": u.vulnerable = false
		if kind=="blocked": u.guard = 25
		var powered := kind not in ["guard","passive"]
		if powered: pilot.burst = 1
		var reach := u.radius+field.contact_radius(field.rushing(pilot))
		var start := -R*(reach+4)
		var before := field.shield
		var last := s.last_ram
		var arcs := []
		s.visual.connect(func(k: String,p: Vector2,n: Vector2) -> void: arcs.append([k,p,n]))
		field.protected_ticks = 19
		pilot.vel = R*1200
		pilot.pos = start+pilot.vel*Model.DT
		field.resolve(pilot,start)
		check(pilot.pos.x<=-reach and pilot.vel.x<0,"protected fleet bounce "+kind)
		if kind not in ["immune","blocked"]:
			check(arcs==[["blocked",u.p-R*u.radius,-R]],"one quiet mark on the deflecting surface "+kind)
		check(field.shield==before and not field.taken and field.protected_ticks==19,"no damage, repair or extended guard "+kind)
		check(not field.ram_ok and s.last_ram==last and u.hp==u.cap and u.ray==17 and not u.exposed,"no hit, damage or interrupt "+kind)
		if not powered:
			check(s.redirect<0,"passive deflection grants no ignition "+kind)
			continue
		check(s.redirect-s.now==s.RETURN_WINDOW and s.counts.is_empty(),"only a steering window opens "+kind)
		for i in s.KICK_STEPS:
			var pre := pilot.pos
			var push := s.begin(pilot,U if i==0 else Z)
			pilot.step(Z,U,false,push,false,false,INF,s.redirected)
			s.move(pilot,false)
			field.resolve(pilot,pre)
			if i+1<s.KICK_STEPS: check(not pilot.boosted and pilot.rebound_left>0,"new deflection owns the full kick "+kind)
		check(s.redirected and pilot.vel.is_equal_approx(U*pilot.tune.boost_speed) and not pilot.rebound_left,"fresh press clears the deflection "+kind)
		check(is_equal_approx(pilot.fuel_spent,Model.IGNITION) and not s.returning() and s.chain==(2 if last==97 else 0),"pay once without return credit "+kind)
		if kind=="same": check(not s.can_hit(u.get_instance_id()),"deflection cannot bypass the same hull cooldown")
	var field := fleet(true)
	var u := field.make("S",Z,50000)
	var pilot := field.craft
	pilot.pos = -R*(u.radius+D.HIT_RADIUS-3)
	pilot.vel = -R*120
	fly(field)
	check(not pilot.rebound_left and not field.taken and u.hp==u.cap,"leaving an overlap cannot trigger a hit")
	field.protected_ticks = 12
	pilot.pos = -R*(u.radius+D.HIT_RADIUS+4)
	pilot.vel = R*980
	for i in 18: fly(field,U)
	check(pilot.pos.x< -u.radius-D.HIT_RADIUS-65 and u.hp==u.cap,"holding forward still opens a clean gap")
	pilot.pos = -R*(u.radius+D.HIT_RADIUS+4)
	pilot.vel = Z
	pilot.rebound = Z
	pilot.rebound_left = 0
	field.protected_ticks = 12
	var gap := INF
	for i in 33:
		u.prev = u.p
		u.p -= R*22
		fly(field)
		gap = minf(gap,u.p.x-pilot.pos.x-u.radius-D.HIT_RADIUS)
	check(gap>=0 and pilot.vel.x<=0,"fast hull pushes a stationary pilot without crossing")
	check(not field.taken and not field.protected_ticks and not pilot.rebound_left and u.hp==u.cap,"continuous shove is one contact even after protection ends")
	check(not field._pin_steps,"being carried by a single hull cannot trigger the squeeze release")

	field = fleet(true)
	u = field.make("S",Z,50000)
	pilot = field.craft
	field.resolve(pilot,Z)
	check(pilot.pos==Z and not pilot.rebound_left and u.hp==u.cap,"a stationary overlap cannot manufacture a hit")
	pilot.burst = 1
	pilot.boost_dir = R
	pilot.pos = -R*(u.radius+D.RAM_RADIUS-1)
	field.resolve(pilot,pilot.pos)
	check(pilot.pos.x<=-u.radius-D.RAM_RADIUS and u.hp<u.cap,"a deliberate point-blank ram still intercepts")

func quiet_contact() -> void:
	for case: String in ["slow","carried","incoming","overlap"]:
		var field := fleet(false)
		var pilot := field.craft
		var u := field.make("S",Z,50000)
		var cues := []
		field.style.visual.connect(func(k: String,_p: Vector2,_n: Vector2) -> void: cues.append(k))
		field.protected_ticks = 15
		var start := -R*(u.radius+D.HIT_RADIUS+(-1 if case=="overlap" else 1))
		match case:
			"slow": pilot.vel = R*285
			"carried":
				pilot.vel = R*1050
				u.p = R*14
			"incoming": u.p = -R*9
			"overlap": pilot.vel = R*720
		pilot.pos = start+pilot.vel*Model.DT
		field.resolve(pilot,start)
		check(field.ram_unit==u and not field.taken and pilot.pos.distance_to(u.p)>=D.HIT_RADIUS+u.radius-0.001,
				"protected contact keeps the solid edge "+case)
		check(cues==(["blocked"] if case=="incoming" else []),
				"only fast relative approach from outside flashes "+case)

func fleet_order() -> void:
	var field := fleet(true)
	var pilot := field.craft
	pilot.burst = 1
	pilot.vel = R*1200
	pilot.pos = pilot.vel*Model.DT
	var rear := field.make("S",R*115,50000)
	var front := field.make("S",R*106,50000)
	var behind := field.make("rank",Z,1000)
	var first := field.make("rank",Z,1000)
	for u: Lab.Sector.Unit in [behind,first]:
		u.owner = front
		u.p = R*(u.radius+D.RAM_RADIUS+(9 if u==behind else 1))
		u.prev = u.p
	field.resolve(pilot,Z)
	check(first.hp<first.cap and behind.hp==behind.cap,"breach pierces only light hulls before the first solid face")
	check(field.ram_unit==front and rear.hp==rear.cap and field.style.chain==1,"nearest hull wins regardless of spawn order")
	check(pilot.vel.x<0 and field.style.targets.size()==2,"one rebound after piercing the escort")
	for a: float in [0.0,72.0]:
		field = fleet(false)
		pilot = field.craft
		var one := field.make("S",R.rotated(deg_to_rad(a))*96,50000)
		var two := field.make("S",R.rotated(-deg_to_rad(a))*96 if a else -R*102,50000)
		pilot.pos = -R
		pilot.vel = R*1370
		var gap := INF
		for i in 30:
			fly(field)
			gap = minf(gap,minf(pilot.pos.distance_to(one.p),pilot.pos.distance_to(two.p))-96)
		check(gap>=-0.001 and field.taken==1 and not pilot.rebound_left,"no repeated kick or penetration in a narrow gap or corner")

func overlap_exit() -> void:
	for armed: bool in [false,true]:
		var field := fleet(armed)
		if not armed: field.shield = 0
		var pilot := field.craft
		var u := field.make("S",-R*85,50000)
		pilot.vel = -R*1200
		pilot.pos = pilot.vel*Model.DT
		pilot.burst = 1 if armed else 0
		pilot.boost_dir = -R
		u.p += pilot.pos
		field.resolve(pilot,Z)
		check(not pilot.rebound_left and not field.taken and u.hp==u.cap,"equal motion at different world positions is not a new hit")
	for distance: float in [1,30]:
		var field := fleet(false)
		field.shield = 0
		field.protected_ticks = 18
		var pilot := field.craft
		var rear := field.make("S",-R*distance,50000)
		var front := field.make("S",R*100,50000)
		pilot.vel = R*1200
		pilot.pos = pilot.vel*Model.DT
		field.resolve(pilot,Z)
		check(field.ram_unit==front and pilot.pos.x>rear.p.x and pilot.pos.length()<23,"a kick cannot eject through a neighbour we were leaving")
		for i in 26: fly(field,R)
		check(pilot.pos.y>rear.radius+D.HIT_RADIUS and not field.taken,"lateral steering clears the overlap without a repeat hit")

func pressure_release() -> void:
	var field := fleet(false)
	field.protected_ticks = 20
	var pilot := field.craft
	pilot.fuel = 0
	var fore := field.make("S",Z,5000)
	var aft := field.make("K",Z,5000)
	fore.p = R*(fore.radius+D.HIT_RADIUS)
	aft.p = -R*(aft.radius+D.HIT_RADIUS)
	fore.prev = fore.p
	aft.prev = aft.p
	field.ram_unit = fore
	# A slow contact with just one ship does not count. Nor does an
	# interrupted squeeze carry over the missing steps into a new one.
	aft.entry_delay = 1
	field._ease_pinch(pilot,0)
	check(field._pin_steps==0,"ignore incoming ships")
	aft.entry_delay = 0
	for i in 7: field._ease_pinch(pilot,i)
	check(field._pin_steps==7 and pilot.vel==Z,"short pressure leaves normal rebound alone")
	pilot.thrust = U
	field.resolve(pilot,Z)
	check(not field._pin_steps and not pilot.rebound_left,"one free step cancels the counter")
	field.ram_unit = fore
	for i in 8: field._ease_pinch(pilot,i)
	check(pilot.vel.dot(U)>0 and pilot.vel.x==0 and pilot.rebound==pilot.vel,"closed faces slide in the steered direction")
	var contact_guard := field.protected_ticks
	for t in 24:
		fly(field)
		for u in field.units:
			check(pilot.pos.distance_to(u.p)>=u.radius+D.HIT_RADIUS-0.001,"slide stays outside both surfaces")
	check(is_equal_approx(pilot.pos.y,-44.0) and not pilot.rebound_left and pilot.vel.length()<1.0,"release decays without thrust")
	check(not pilot.boosted and pilot.fuel_spent==0 and field.taken==0 and not field.protected_ticks and contact_guard==20,
			"no extra ignition, hit or protection")
	check(not field.style.chain and field.style.targets.is_empty() and fore.hp==fore.cap and aft.hp==aft.cap,
			"a release is not an attack")

	field = fleet(true)
	pilot = field.craft
	var anchor := field.make("E",Z,5000)
	anchor.p = -R*(anchor.radius+D.HIT_RADIUS)
	anchor.prev = anchor.p
	field.ram_unit = anchor
	for tilt: float in [-51,51]:
		var wing := field.make("orbit",Z,5000)
		wing.owner = anchor
		wing.p = R.rotated(deg_to_rad(tilt))*(wing.radius+D.HIT_RADIUS-1)
		wing.prev = wing.p
	# A light wing just out of touch can still seal the first slide step.
	var blocking := field.units[2]
	var normal := blocking.p.normalized()
	blocking.p = normal*(blocking.radius+D.HIT_RADIUS+10)
	blocking.prev = blocking.p
	field._ease_pinch(pilot,7)
	check(not field._yielding and pilot.vel.x>0,"an open first step never phases an escort")
	pilot.vel = Z
	pilot.rebound = Z
	pilot.rebound_left = 0
	blocking.p = normal*(blocking.radius+D.HIT_RADIUS+5.4)
	blocking.prev = blocking.p
	field._ease_pinch(pilot,7)
	var light := field._yielding
	check(light and light.owner==anchor and pilot.vel.x>0,"only a sealing light escort can yield")
	if not light: return
	var other := field.units[1] if field.units[2]==light else field.units[2]
	other.entry_delay = 1
	# A real ignition may still pierce the yielding escort.
	pilot.boost_dir = light.p.normalized()
	pilot.burst = 1
	pilot.vel = pilot.boost_dir*900
	pilot.pos = pilot.vel*Model.DT
	field.resolve(pilot,Z)
	check(not field._yielding and light.hp<light.cap and other.hp==other.cap
			and anchor.cap-anchor.hp==light.cap-light.hp and field.style.targets.size()==1,
			"a pierce debits the escort's share of its carrier health exactly once")
	check(not field.style.chain and not field.taken,"light wings pay no extra combo or contact damage")
	# Revisit the other two exits from the temporary exception.
	pilot.burst = 0
	pilot.pos = R*800
	field._yielding = light
	field._resolve_hulls(pilot,pilot.pos)
	check(not field._yielding,"clear the exception when the pilot leaves the wing")
	field._yielding = light
	field.units.erase(light)
	field._resolve_hulls(pilot,pilot.pos)
	check(not field._yielding,"a wing removed during a transition cannot retain the exception")

	field = fleet(false)
	pilot = field.craft
	for degrees: int in [0,120,240]:
		var u := field.make("S",Z,5000)
		u.p = R.rotated(deg_to_rad(degrees))*(u.radius+D.HIT_RADIUS-1)
		u.prev = u.p
	field.ram_unit = field.units[0]
	field._ease_pinch(pilot,7)
	check(not field._yielding,"a sealed triangle of main hulls cannot grant passage")

func seam_pressure() -> void:
	var field := fleet(false)
	field.arena_size = Vector2(2240,1260)
	field.shield = 0
	var pilot := field.craft
	var half := field.arena_size.x*0.5
	var enemy := field.make("S",Z,50000)
	enemy.p = Vector2(-half+enemy.radius+90,1)
	enemy.prev = enemy.p
	field.make("S",-enemy.p,50000)
	pilot.pos = R*(half-Model.Tuning.ENTRY-4)
	pilot.vel = R*1200
	var wraps := 0
	for tick in 40:
		fly(field,U if tick else Z)
		var jump := field.crossing(pilot)
		if jump!=Z: wraps += 1
		pilot.pos -= jump
	check(wraps>0 and wraps<=3 and field.taken==1,"a slight slide between occupied exits cannot re-kick when recoil expires")

func moving_hulls() -> void:
	var field := fleet(false)
	field.protected_ticks = 17
	var pilot := field.craft
	for angle: float in [-72,72]:
		var axis := R.rotated(deg_to_rad(angle))
		var u := field.make("S",axis*103.5,50000)
		u.p = axis*88.5
	field.resolve(pilot,Z)
	for u in field.units:
		check(pilot.pos.distance_to(u.p)>=u.radius+D.HIT_RADIUS-0.001,"converging corner clears both moving faces")
	check(pilot.pos.x<0 and not field.taken,"corner opens on the incoming side")
	field = fleet(false)
	field.make("A",Z,50000)
	pilot = field.craft
	pilot.pos = -R*3
	pilot.vel = R*810
	fly(field)
	check(pilot.vel.x<0 and pilot.pos.x>=-3-float(pilot.tune.boost_speed)*Model.DT-0.01,"a hull reforming over the pilot cannot teleport it to the far rim")

	for heading: Vector2 in [U,-R,R]:
		field = fleet(true)
		pilot = field.craft
		var u := field.make("S",Z,50000)
		pilot.pos = -R*(u.radius+D.RAM_RADIUS+4)
		pilot.vel = R*740
		for i in 9:
			u.prev = u.p
			u.p -= R*30
			var pre := pilot.pos
			field._timers(pilot,false)
			var push := field.style.begin(pilot,R if i==0 else (heading if i==1 else Z))
			pilot.step(Z,R if i==0 else heading,false,push,false,false,INF,field.style.redirected)
			field.style.move(pilot,false)
			field.resolve(pilot,pre)
		check(field.style.redirected and field.style.chain==(2 if heading==R else 1),"only an inward return hits a hull that is still pushing the pilot")
		if heading!=R:
			check(pilot.vel.is_equal_approx(heading*pilot.tune.boost_speed) and field.protected_ticks==16,"paid escape keeps its speed without refreshing guard")
			check(pilot.pos.distance_to(u.p)>=u.radius+D.HIT_RADIUS,"a sideways escape cannot clip the advancing face")

func _ready() -> void:
	target_history()
	fleet_contacts()
	quiet_contact()
	fleet_order()
	pressure_release()
	overlap_exit()
	seam_pressure()
	moving_hulls()
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	timing()
	repeat_hull()
	boundaries()
	transfer()
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()
