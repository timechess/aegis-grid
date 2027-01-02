extends "res://tests/fixtures/TestSuite.gd"

const Lab := preload("res://src/app/Game.gd")
const Build := preload("res://tests/fixtures/BuildFixture.gd")
const Sector := preload("res://src/combat/Sector.gd")
const Rules := Lab.Run.BossRush.Rules
const Source := Sector.Source
const Kind := Sector.Kind
const Z := Vector2.ZERO
const X := Vector2.RIGHT
var lab := Lab.new()
var d: Sector
var ship: Sector.Model
var b: Variant
var c: Sector.Unit
var run: Lab.Run
var fit := {}

# The chart tests enforce legal routes. Exercise the individual terms here
# before combining them so one modifier cannot hide another's failure.
func arena(key: String, picks: Dictionary, inherited := "") -> void:
	run = Lab.Run.new()
	run.fleet_rng.seed = 8721
	run.p.rng.seed = 9123
	var rush := Lab.Run.BossRush.new()
	rush.prepare_ship(run,fit,picks)
	rush.order.assign([key])
	rush.survivors = inherited
	rush.next_fight(run)
	lab.campaign = run
	lab.flow.launch(run.voyage)
	d = lab.sector
	d.intro = 0
	ship = lab.ship
	d.craft = ship
	b = d.boss
	c = b.core
	check(c.k==key,"selected opponent "+key)
	check(b.empowered==picks.has(Rules.BOSS[key]),"specific boss only "+key)

func step(count: int) -> void:
	for i in count:
		d.protected_ticks = 99
		d.begin(ship,d.time+1,false)
		d.resolve(ship,ship.pos)

func scale_and_repair() -> void:
	arena("K",{})
	var base := c.cap
	var hit := c.attack
	for n in range(1,4):
		arena("K",{"plating":n,"barrage":mini(n,2),"barrier":mini(n,2),"regrowth":mini(n,2)})
		check(absf(float(c.cap)/base-[1.,1.5,1.8,2.2][n])<.001,"hull scale")
		check(is_equal_approx(c.attack,hit*(1.+.3*mini(n,2))),"attack scale")
		var shield := roundi(c.cap*.1*mini(n,2))
		check(c.trial.shield==shield,"shield uses the final hull cap")
		d.apply_damage(c,shield-1)
		check(c.hp==c.cap and c.trial.shield==1,"shield first")
		var wound := floori(c.cap*.15)
		d.apply_damage(c,wound+1)
		check(c.hp==c.cap-wound and c.trial.shield==0,"hull spill")
		for tick in range(1,301):
			d.battle = tick
			d.trial.update_units(d)
		check(c.hp==c.cap-wound and c.trial.shield==0,"strict five second wait")
		for tick in range(301,361):
			d.battle = tick
			d.trial.update_units(d)
		check(c.trial.shield==floori(c.cap*.01*mini(n,2)),"one second of shield recovery")
		check(c.hp==c.cap-wound+(0 if n==1 else floori(c.cap*.01)),"hull has its own wait")
		var old_hp := c.hp
		d.apply_damage(c,1)
		check(c.trial.last_hit==360 and c.trial.last_hull==0,"shield hits do not postpone hull regeneration")
		for tick in range(361,661):
			d.battle = tick
			d.trial.update_units(d)
		check(c.hp>old_hp,"hull repairs after the full delay")
	for n in range(1,4):
		var picks := {}
		for key: String in Rules.RESISTS: picks[key] = n
		arena("J",picks)
		for kind: int in [Source.MAIN,Source.TRAIL,Source.IMPACT,Source.DOT]:
			check(d.adjusted(c,100,kind)==100-20*n,"resistance tier %d / %d"%[n,kind])
		check(d.adjusted(c,100,Source.SIDE,"laser_resist")==100-20*n,"laser resistance")
	arena("J",{"cannon_resist":2,"cold":2,"laser_resist":1})
	ship.energy = d.pacts.heat
	check(d.adjusted(c,100,Source.MAIN)==12,"cold and cannon multiply")
	check(d.adjusted(c,100,Source.SIDE,"laser_resist")==80,"laser is independent of cannon and cold")
	ship.energy = d.pacts.heat*.5
	check(d.adjusted(c,100,Source.MAIN)==60,"half heat lifts cold")
	var small := 0
	for i in 10: small += d.adjusted(c,1,Source.MAIN)
	check(small==6,"fractional absorption conserves small hits")

func escort_group(index: int) -> Array[Sector.Unit]:
	var group: Array[Sector.Unit] = []
	for u in d.units:
		if u.trial.squad==index: group.append(u)
	return group

func escorts() -> void:
	for n in range(1,4):
		arena("J",{"escort":n,"veterancy":mini(n,2),"formation":n,"cover":1,"rotation":1,"legacy":2,"reserves":2,"remnant":2})
		var group := escort_group(0)
		check(group.size()==(4 if n==2 else 3),"initial escort complement")
		var elite := 0
		for u in group:
			if u.k in Sector.Stats.ELITE: elite += 1
			var pool := u.cap
			for child in d.units:
				if child.parent==u: pool += child.cap
			check(pool==roundi(run.voyage.hp(u.k)*(2. if n==1 else 2.5)),"escort hull")
		check(elite==[0,0,1,3][n],"escort composition")
		var reduced: int = [0,70,50,20][n]
		d.battle = 119
		check(d.adjusted(c,100)==reduced,"formation before cover")
		d.battle = 120
		check(d.adjusted(c,100)==roundi(reduced*.6),"two seconds of uninterrupted cover")
		d.apply_damage(group[1],10000)
		check(group[1].hp==group[1].cap and d.trial.covered(120),"inactive escort cannot be hurt")
		d.apply_damage(group[0],1)
		check(not d.trial.covered(120),"damage removes extra cover")
		var attack := group[2].attack
		group[2].hp = 1
		d.apply_damage(group[0],999999)
		check(not group[1].trial.protected and group[2].trial.protected,"rotation queue advances once")
		check(group[2].hp==group[2].cap and is_equal_approx(group[2].attack,attack*1.4),"legacy restores and buffs")
		d.kill(group[1])
		check(is_equal_approx(group[2].attack,attack*1.8),"legacy stacks additively")
		c.hp = floori(c.cap*.7)
		d.trial.reserve_wave(d)
		d.trial.reserve_wave(d)
		check(escort_group(1).size()==group.size() and escort_group(2).is_empty(),"one reserve at seventy percent")
		c.hp = floori(c.cap*.3)
		d.trial.reserve_wave(d)
		check(escort_group(2).size()==group.size() and not escort_group(2)[0].trial.protected,"second reserve has independent rotation")
		var remaining := d.trial.escorts
		d.kill(c)
		var fleet := d.trial.survivors
		check(fleet.length()==remaining,"remaining aircraft recorded before withdrawal")
		arena("O",{"escort":n,"remnant":2},fleet)
		check(d.trial.escorts==group.size()+remaining,"survivors transferred to next opponent")
		for i in fleet.length():
			check(escort_group(0)[group.size()+i].k==fleet[i],"exact inherited class")
		arena("O",{"escort":n,"remnant":1},fleet)
		check(c.trial.reserve==roundi(c.cap*.05*remaining),"nonregenerating shield")
		d.apply_damage(c,c.trial.reserve)
		d.battle = 1600
		d.trial.update_units(d)
		check(c.hp==c.cap and not c.trial.reserve,"reserve is consumed only once")
	arena("D",{"escort":1,"reserves":1,"cover":2,"legacy":1})
	var first := escort_group(0)
	first[2].hp = 1
	d.kill(first[0])
	check(first[2].hp==1+roundi(first[2].cap*.3),"partial legacy")
	d.battle = 120
	check(d.adjusted(c,100)==20,"high cover")
	for i in range(1,3): d.kill(first[i])
	check(d.adjusted(c,100)==100,"all formation effects end when escorts are gone")
	c.hp = floori(c.cap*.5)
	d.trial.reserve_wave(d)
	check(d.trial.escorts==3 and not d.trial.covered(120),"half health reserve restarts cover timer")

func last_stand() -> void:
	arena("O",{"escort":1,"nightmare":1,"rotation":1,"regrowth":2})
	var group := escort_group(0)
	d.apply_damage(group[0],99999)
	check(group[0].hp==1 and not group[0].dead and group[1].trial.protected,"escort holds its slot")
	d.battle = 299
	d.trial.update_units(d)
	d.apply_damage(group[0],10)
	check(group[0].hp==1 and group[0].trial.expires==300,"second lethal hit cannot extend countdown")
	d.battle = 300
	d.trial.update_units(d)
	check(group[0].dead and not group[1].trial.protected,"advance after five seconds")
	b.phase = 3
	d.apply_damage(c,999999)
	check(c.hp==1 and not c.dead,"boss holds at one")
	d.battle = 600
	d.trial.update_units(d)
	check(c.dead and d.trial.withdrawing and d.trial.escorts==0,"boss expires and surviving escorts leave")

func fitted_stats() -> void:
	arena("K",{})
	var base := d.pacts.base
	var trace := d.pacts.base_trail
	var armor := d.pacts.armor
	var shield := d.pacts.shield
	var ram := d.pacts.ram_shield_bonus() if d.pacts.advanced(d.pacts.RAM) else 0.
	var restore := d.pacts.shield_regen
	var fuel := ship.fuel
	var lock := ship.lock_steps
	for n in range(1,3):
		var fraction := .7 if n==1 else .5
		arena("K",{"brownout":n,"disrepair":n,"outage":n,"blackout":n,"ration":n})
		for i in 2:
			var p := run.p
			check(is_equal_approx(p.base,base*fraction) and is_equal_approx(p.base_trail,trace*fraction),"base firepower applied once")
			var combined := shield-ram+(p.ram_shield_bonus() if ram else 0.)
			check(is_equal_approx(p.armor,armor*fraction) and is_equal_approx(p.shield,combined*fraction),"defenses and their armor-to-shield conversion apply once")
			check(is_equal_approx(p.shield_regen,restore*(1.-n*.5)),"grid isolation")
			run.rebuild()
		check(is_equal_approx(ship.fuel,fuel*(1.-n*.5)),"entry fuel allowance")
		arena("K",{"confusion":n,"last_shield":1,"suppression":1,"grounded":1,"shutdown":1})
		var active := 0
		for i in run.p.layers.size():
			if run.p.active(i) and fit.layers[i]>0:
				active += 1
				check(run.p.layers[i]==floori(fit.layers[i]*fraction),"only active layers shrink once")
		check(active>0 and fit==run.rush.loadout,"loadout remains pristine")
		check(d.pacts.shield==1. and d.shield==1. and d.pacts.armor_regen==0.,"hard shield lock and armor suppression")
		check(not ship.can_ignite() and not ship.can_ignite(true),"no ignition")
		d.charge = 100.
		d.begin(ship,1,true)
		check(d.pulse==0 and d.charge==100.,"overdrive inhibited")
	for n in range(1,4):
		arena("K",{"heat":n,"shortage":n})
		ship.fuel = 0.
		ship.energy = ship.pacts.heat*.5
		ship.quiet = ship.COOL_WAIT
		var before := ship.energy
		ship.step(Z,X,false,Z)
		check(is_equal_approx(ship.fuel,ship.REFUEL_RATE*ship.DT*[1.,.7,.4,0.][n]),"natural refuel scale")
		check(is_equal_approx(ship.energy-before,ship.COOL_RATE*(1.+d.pacts.cooling_bonus())*ship.DT*[1.,.7,.4,.2][n]),"vent scale")
		check(ship.lock_steps>lock,"slower lock cooling")
		check(is_equal_approx(ship.refuel(18.),18.),"explicit module fuel survives shortage")

func costs() -> void:
	for n in range(1,3):
		arena("K",{"throttle":1,"embargo":n,"rust":n,"drain":n,"wear":n,"thrust":n,"backlash":n})
		d.charge = 0.
		step(1)
		check(d.hit_unit(c,c.p+X*90,X,false,20.) and d.charge==0.,"main fire cannot self-charge")
		d.power(32.)
		check(d.charge==32.,"external charge still granted")
		d.pulse = 58
		d.trial.phase_end(d)
		check(d.charge==(16. if n==1 else 0.) and d.pulse==(58 if n==1 else 0),"phase embargo")
		d.shield = d.pacts.shield
		d.armor = d.pacts.armor
		d.battle = 600
		d.trial.advance(d,ship)
		check(is_equal_approx(d.shield,d.pacts.shield*(.97 if n==1 else .95)),"shield decay")
		check(is_equal_approx(d.armor,d.pacts.armor*(1.-.03*n)),"rust ignores shield")
		for i in 25:
			d.battle += 60
			d.trial.advance(d,ship)
		check(is_equal_approx(d.shield,d.pacts.shield*(.5 if n==1 else 0.)),"shield decay floor")
		d.armor = 1.
		d.battle = 2400
		d.trial.advance(d,ship)
		check(d.armor==0,"rust can end a run")
		d.armor = d.pacts.armor
		for i in 301:
			ship.fire_interval_scale = 1.
			d.trial.flight(ship,Z,true)
		check(is_equal_approx(ship.fire_interval_scale,2. if n==1 else 5.),"barrel wear caps")
		for i in 60: d.trial.flight(ship,Z,false)
		check(d.trial.fire_ticks==0,"cease fire resets wear")
		var before := ship.energy
		for i in 240-n*60: d.trial.flight(ship,X,false)
		check(is_equal_approx(before-ship.energy,10.*n),"continuous thrust heat")
		d.trial.flight(ship,Z,false)
		check(d.trial.drive_ticks==0,"release thrust resets counter")
		ship.locked = true
		d.shield = 0
		d.protected_ticks = 0
		d.hurt(10.,Kind.FIELD,X)
		check(is_equal_approx(d.armor,d.pacts.armor-(15. if n==1 else 25.)),"heat backlash")

func boundaries() -> void:
	for n in range(1,3):
		arena("J",{"toll":n,"cordon":n,"drought":n})
		ship.vel = X*311
		ship.pos = X*(d.half_size.x+4.)
		ship.fuel = 50.
		lab._wrap_player(true)
		check(ship.pos.x<0 and is_equal_approx(ship.fuel,50.-15.*n),"seam toll")
		var locks := d.trial.lock_until
		check(locks[1]==(240 if n==1 else 360) and locks[0]==(0 if n==1 else 360),"one or both edges lock")
		ship.pos = X*(d.half_size.x+4.)
		lab._wrap_player(true)
		check(ship.pos.x>0 and ship.vel.x<0 and is_equal_approx(ship.fuel,50.-15.*n),"locked edge reflects without charge")
		d.battle = locks[1]
		ship.vel = X*300
		ship.pos = X*(d.half_size.x+4.)
		ship.fuel = 1.
		lab._wrap_player(true)
		check(ship.vel.x<0 and ship.pos.x>0 and ship.fuel==1.,"cannot pay reflects without partial spend")
		var r := d.spawn(Kind.DIRECT,ship.pos-X*50+Vector2(0,d.HIT_RADIUS+12),X*600,5.,5.,30)
		r.previous = r.pos
		r.pos += X*100
		d.charge = 0.
		d._graze(ship,ship.pos,Z)
		check(r.grazed and ship.fuel==1. and d.charge==(2. if n==1 else 0.),"graze resources only")
	var original := fit
	fit = fit.duplicate(true)
	fit.slots[0] = Lab.Run.new().card(105,false)
	arena("K",{"shortage":3,"ration":2})
	check(ship.fuel==0 and run.has(105),"empty with wind bottle")
	ship.pos = X*(d.half_size.x+4.)
	ship.vel = X*300
	lab._wrap_player(true)
	check(ship.fuel==18.,"wind bottle still restores fuel on a successful crossing")
	fit = original

func hazards() -> void:
	for n in range(1,3):
		arena("J",{"pursuit":n,"scorch":n,"thermal":n,"shrapnel":n,"fragile":n})
		for tick in range(1,361):
			ship.pos = X*tick
			d.battle = tick
			d.trial.advance(d,ship)
			d.advance_zones()
		var count := 1 if n==1 else 3
		check(d.zones.size()==count*2,"one residual per mark")
		for i in count:
			var z := d.zones[i*2]
			var fire := d.zones[i*2+1]
			check(z.tag=="pursuit" and z.width==120 and z.a==X*(360-(count-1-i)*60),"sampled position "+str(i))
			check(z.windup-z.age==90+i*24 and z.independent,"full 1.5 s warning and 0.4 s spacing")
			check(fire.period==30 and fire.duration==n*180 and fire.hurt_scale==.25,"independent residual timing")
		b.interrupt(d,10,ship.pos)
		check(d.zones.size()==count*2,"stagger preserves world hazards")
		d.zones.clear()
		ship.energy = 0.
		ship.vel = Vector2(0,800)
		d.trial.overheat(d,ship)
		d.trial.overheat(d,ship)
		check(d.zones.size()==n,"only one thermal trigger per lock")
		check(d.zones[0].windup==60 and d.zones[0].duration==60 and is_equal_approx(d.zones[0].a.x,ship.pos.x),"thermal axis follows velocity")
		if n==2: check(is_equal_approx(d.zones[1].b.y,ship.pos.y),"thermal cross")
		d.zones.clear()
		var limit := 12 if n==1 else 6
		for i in limit:
			var value := d.trial.intercept(d,X*i,4)
			check(value==(8 if n==1 else 2147483647),"trail attrition")
		check(d.zones.size()==1 and d.zones[0].tag=="shrapnel" and d.zones[0].a==X*(limit-1) and d.zones[0].width==150,"mine on last interception")
	arena("J",{"pursuit":2,"scorch":1})
	d.shield = 0
	d.armor = 10000.
	d.mods = null
	for i in 3:
		var patch := d.zone("scorch",c,Sector.Zone.Shape.DISK,ship.pos,ship.pos,120,1+i*24,180)
		patch.hurt_scale = .25
		patch.period = 30
	for i in 228:
		d.advance_zones()
		d.resolve_zones(ship)
	check(d.taken==18 and is_equal_approx(d.armor,10000.-c.attack*.25*18),"overlapping fields apply every pulse on independent clocks")

func first_fleet() -> void:
	arena("K",{"kite":1})
	step(1)
	step(b.windup+b.dash_time-1)
	var echo: Sector.Zone = d.zones.back()
	check(echo.tag=="sun_return" and echo.a==b.finish and echo.b==b.start_pos and echo.hurt_scale==.55,"original dive echoed backwards")
	b.interrupt(d,90,ship.pos)
	step(59)
	check(echo in d.zones and not echo.active(),"echo survives stagger")
	step(1)
	check(echo.active(),"return exactly a second after passing")
	b.change_phase(d)
	var returns := {}
	for tick: int in b.transition:
		step(1)
		for z in d.zones:
			if z.tag=="sun_return" and z.age==1: returns[z.a] = z
	check(returns.size()==4,"every phase pass produces one independent return")
	for z: Sector.Zone in b.passes:
		check(returns.has(z.b) and returns[z.b].b==z.a and returns[z.b].hurt_scale==z.hurt_scale,"reverse pass retains its damage")
	arena("J",{"jelly":1})
	step(1)
	step(b.windup-2)
	var far := -1.
	var where := Z
	for u: Sector.Unit in d.live("shade"):
		if u.p.distance_to(ship.pos)>far:
			far = u.p.distance_to(ship.pos)
			where = u.p
	d.active.clear()
	step(1)
	check(c.p.is_equal_approx(where) and d.active.size()>9,"salvo followed by farthest lamp exchange")
	for shot in d.active:
		check(is_equal_approx(shot.damage,c.attack*.78),"equal true and false lantern damage")
	arena("D",{"wyrm":1})
	step(1)
	for part: Sector.Unit in b.joints:
		d.apply_damage(part,part.cap*2)
		b.receive(d,part,part.cap*2)
		check(part.hp==part.cap and not part.weak and c.hp==c.cap,"intact spine blocks all damage paths")
	d.apply_damage(c,1)
	check(c.hp==c.cap-1 and b.wound==0,"only the head can be damaged")

func time_theft() -> void:
	arena("O",{"clock":1})
	d.shield = 0.
	d.protected_ticks = 0
	var bolt := d.spawn(Kind.ROW,Z,X,3.,1.,60)
	bolt.motif = Sector.Stats.BOSSES.find("O")+1
	d._apply_contact(1.,Kind.ROW,X,bolt)
	check(d.trial.frozen==60,"marked projectile steals one second")
	d._apply_contact(1.,Kind.ROW,X,bolt)
	check(d.trial.frozen==60,"zero loss during protection does not stop time")
	d.protected_ticks = 0
	var bell: Sector.Unit = b.summon(d,"bell",X*740)
	var field := d.zone("clock",bell,Sector.Zone.Shape.DISK,ship.pos,ship.pos,55,1,1)
	field.age = 1
	d.resolve_zones(ship)
	check(d.trial.frozen==120,"component and body hits stack")
	d.protected_ticks = 0
	var other := d.spawn(Kind.ROW,Z,X,3.,1.,60)
	d._apply_contact(1.,Kind.ROW,X,other)
	check(d.trial.frozen==120,"unrelated hit does not add time")
	d.active.clear()
	var pos := ship.pos
	var heading := ship.heading
	ship.vel = Vector2(97,131)
	d.charge = 100.
	for i in 120:
		d.protected_ticks = 50
		lab.activate = true
		lab.advance(X,Vector2.DOWN,true,X,true)
	check(ship.pos==pos and ship.heading==heading and lab.bullets.is_empty() and not d.pulse,"all active controls frozen")
	check(d.battle==120 and b.time==120 and d.trial.frozen==0,"enemies and world continue")
	lab.advance(X,Vector2.DOWN,true,Z)
	check(ship.pos!=pos and not d.trial.stopped,"motion resumes on the first free tick")
	d.protected_ticks = 0
	lab.fx.outer = 10.
	lab.fx.until = lab.fx.now+50
	d._apply_contact(1.,Kind.ROW,X,bolt)
	check(lab.fx.outer==9. and d.trial.frozen==60,"a real loss on the outer shield also steals a second")

func foundry() -> void:
	arena("A",{"crab":1})
	step(52)
	var left: Sector.Unit = b.jaws[0]
	var right: Sector.Unit = b.jaws[1]
	right.hp -= 20
	d.kill(left)
	step(179)
	check(b.fractured==1 and right.hp>0 and d.live("vise").size()==1,"broken claw stays down across a cast")
	step(1)
	check(b.jaws.size()==2 and b.jaws[0]!=left and b.jaws[0].hp==left.cap and b.jaws[1]==right and right.hp==right.cap-20,"only severed claw returns at full hull")
	_check_press()
	d.kill(right)
	step(60)
	d.kill(b.jaws[0])
	check(b.stun>0 and b.rebuild_pair and b.reforge_at==0,"second break replaces single reforge with stagger")
	step(b.stun-1)
	check(d.live("vise").is_empty(),"no claw until stagger ends")
	step(1)
	check(b.stun==0 and b.jaws.size()==2 and d.live("vise").size()==2,"both claws reforge")
	_check_press()
	step(154)
	check(d.live("vise").size()==2 and b.phase==1 and not b.transition,"no fake phase transition while pressing")

func _check_press() -> void:
	var fields := 0
	var walls := 0
	for z in d.zones:
		if z.tag=="lateral_press":
			check(not z.passage and z.b==(Vector2.DOWN if fields==0 else X),"cross press axis")
			fields += 1
		elif z.tag=="piston": walls += 1
	check(fields==2 and walls==4,"two real paired presses after reforge")

func concert() -> void:
	arena("R",{"lyre":1})
	step(1)
	b.phase = 2
	c.hp = ceili(c.cap*.5)+1
	step(1)
	check(not b.playing(),"phrase not started above half")
	c.hp = floori(c.cap*.5)
	var chords := 0
	var pins := 0
	var old: int = b.sequence
	for i: int in 4*b.GROUP:
		ship.pos = Vector2(317*cos(i*.07),108*sin(i*.13))
		step(1)
		var f: int = i%b.GROUP
		if f in [0,27,54]:
			check(b.pins.back()==ship.pos and b.pins.size()==f/27+1,"successive positions fixed independently")
			pins += 1
		if i==57: b.interrupt(d,50,c.p)
		if i==210:
			c.hp = floori(c.cap*.26)
			b.change_phase(d)
		if f==81:
			var live := 0
			for z in d.zones:
				if z.independent and z.tag=="string" and z.active(): live += 1
			check(live==3,"all three locked lines strike together even across phase or stagger")
			chords += 1
	step(180)
	check(not b.playing() and chords==4 and pins==12 and b.pins.is_empty(),"four complete groups, only once")
	check(b.sequence>old or b.stats.size()>1,"normal attacks continue during phrase")

func mirror() -> void:
	arena("Y",{"moth":1})
	b.phase = 2
	c.hp = floori(c.cap*.5)
	for n in 2:
		b.sequence = 0
		b.skill_tick = b.length
		b.recovery = 0
		step(1)
		check(b.action=="swap","controlled swap")
		step(b.windup+26)
		var body := c.p
		var twin_pos: Vector2 = b.twin.p
		step(1)
		check(b.inverted==(n==0) and c.p==twin_pos and b.twin.p==body,"colours retain trajectories and exchange damage rules")
		var previous := c.hp
		d.apply_damage(c,70)
		check(c.hp==previous-70,"active colour receives hull damage")
		d.kill(b.twin)
		check(b.stun==116 and b.inverted==(n==0),"opposite colour is breakable and stuns")
		step(b.stun)
		if n==0:
			b.phase = 3
			c.hp = floori(c.cap*.24)
			b.sequence = 0
			step(1)
			check(b.inverted and b.action=="sickle" and b.twin!=null,"inversion survives a normal attack")
			b.phase = 2
			c.hp = floori(c.cap*.5)

func gauntlet() -> void:
	var route := {}
	for id: String in Rules.COST: route[id] = Rules.COST[id].size()
	check(Rules.valid(route),"highest tier route is valid")
	for key: String in Sector.Stats.BOSSES:
		arena(key,route,"SL")
		check(run.rush.risk==134 and d.trial.escorts==5,"full chart "+key)
		var bars: int = b.thresholds.size()
		for shell in bars+1:
			for i in 180:
				d.protected_ticks = 60
				lab.advance(Vector2.UP,X,false,Z)
			var target: int = b.phase
			for i in 600:
				if not b.transition:
					d.apply_damage(c,c.cap*100)
					if b.phase>target or c.trial.expires: break
				d.protected_ticks = 60
				lab.advance(Z,X,false,Z)
			if shell<bars:
				check(b.transition>0 and b.phase==shell+2,"shell preserved "+key)
				step(b.transition)
			else: check(c.trial.expires>0,"final shell enters last stand "+key)
		step(300)
		check(d.finished and c.dead and d.armor>0 and d.trial.escorts==0,"all modifiers can reach victory "+key)
		check(d.trial.reinforcements==2 and d.trial.survivors.length()>0,"both waves and inheritance "+key)

func _snapshot(label: String) -> void:
	lab.flow.gate.finish()
	lab.flow.wave_cue.finish()
	lab._sync(true)
	# External focus changes while rendering a hidden test window must
	# never substitute a pause menu for a combat frame.
	var manual := lab.manual
	lab.manual = false
	await capture_frame("ace-field-"+label)
	check(not lab.halted and not lab.flow.builds.visible,"live battle frame "+label)
	save_frame("ace-field-"+label+"-sm",Vector2i(1120,630))
	lab.manual = manual

func battlefield() -> void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless": return
	for key: String in ["O","R","A","Y","D","K","J"]:
		var chosen := {"plating":2,"barrage":1,"barrier":1}
		if key in ["D","Y"]: chosen.merge({"escort":2,"rotation":1,"veterancy":1,"formation":1,"cover":1,"pursuit":2,"scorch":1,"toll":1,"cordon":2})
		chosen[Rules.BOSS[key]] = 1
		arena(key,chosen)
		if key in ["R","Y"]:
			c.hp = floori(c.cap*.48)
			b.phase = 2
		for i in 500:
			d.protected_ticks = 65
			if key=="A" and i==26: d.kill(b.jaws[0])
			if key=="O" and i==118:
				d.protected_ticks = 0
				var bolt := d.spawn(Kind.ROW,ship.pos,X,3.,1.,60)
				bolt.motif = Sector.Stats.BOSSES.find("O")+1
				d._apply_contact(1.,Kind.ROW,X,bolt)
			var drive := Z
			if key=="K" and i in range(23,99): drive = Vector2.UP
			if key=="R": drive = Vector2.DOWN.rotated(-1.6*i/90.)
			lab.advance(drive,X,false,Z)
			match key:
				"O":
					if i>=129:
						check(d.trial.frozen>0,"stolen second in flight")
						break
				"R":
					if b.score_tick==65: await _snapshot("R-windup")
					if b.score_tick==87: break
				"Y":
					if i>=130: break
				"D":
					if i>=487:
						d.trial.lock_until[0] = d.battle+200
						break
				"A":
					if b.time-b.welded==10: break
				"K":
					var seen := false
					for z in d.zones:
						if z.tag!="sun_return": continue
						if z.age==38: await _snapshot("K-windup")
						if z.age==z.windup+z.duration/2:
							check(z.active() and not z.spent,"live return pass")
							seen = true
							break
					if seen: break
				"J":
					if b.time-b.swap_time==10: break
		check(key!="K" or b.time<300,"reverse flyby captured")
		await _snapshot(key)
	arena("R",{"shrapnel":2,"pursuit":1,"thermal":2,"scorch":1})
	for i in 6: d.trial.intercept(d,Vector2(520,210),1)
	d.trial._disk(d,"pursuit",Vector2(-760,237),120.,91,180)
	ship.heading = X.rotated(-.41)
	ship.energy = 0.
	d.trial.overheat(d,ship)
	for i in 150:
		d.protected_ticks = 60
		lab.advance(Z,X,false,Z)
		if i in [43,63,118]: await _snapshot("zone-"+str(i))

func _ready() -> void:
	add_child(lab)
	lab.set_process(false)
	lab.set_physics_process(false)
	lab.preferences.muted = true
	lab.preferences.music_off = true
	lab.preview_mix(lab.preferences)
	lab.flow.title()
	fit = Build.trial_fit()
	scale_and_repair()
	escorts()
	last_stand()
	fitted_stats()
	costs()
	boundaries()
	hazards()
	first_fleet()
	time_theft()
	foundry()
	concert()
	mirror()
	gauntlet()
	await battlefield()
	await lab.audio.shutdown()
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()
