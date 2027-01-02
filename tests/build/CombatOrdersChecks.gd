extends "res://tests/fixtures/ModuleFixture.gd"

const S := Run.Strategy

func small_pacts() -> void:
	for elite: bool in [false,true]:
		equip([146,136],elite)
		p.layers[P.AIM] = 20
		for i in 3: hit(a)
		fx.miss()
		for i in 3: hit(a)
		check(fx.terminal.shots.has(146),"progress survives a miss")
		hit(a)
		var beam := p.base*(3.6 if elite else 2.6)
		check(is_equal_approx(b.hp,3000-beam),"beam hits a second hull at printed damage")
		equip([147,137],elite)
		p.layers[P.VOLLEY] = 10
		for i in 9: fx.terminal.fire(Z,R)
		check(fx.terminal.seekers.is_empty(),"no rockets early")
		fx.terminal.fire(Z,R)
		check(fx.terminal.seekers.size()==4,"four seekers")
		check(fx.cooldown[147]==lab.tick+24,"Backbeat ready after ten shots at 25 Hz")
		for i in 26:
			jump(1)
			fx.terminal.step()
		var volley := roundi(p.base*(2.3 if elite else 1.5))*4
		check(is_equal_approx(a.hp,3000-volley) and b.hp==3000,"four missiles on nearest target")
		equip([148,138],elite)
		p.layers[P.REPAIR] = 20
		s.heading = R
		a.p = -R*210
		fx.terminal.hammer()
		check(fx.ready(148),"empty cone does not consume cooldown")
		b.p = R.rotated(deg_to_rad(59))*330
		s.gun = -R
		check(not p.active(P.RAM) and p.active(P.REPAIR),"148 requires Carapace alone")
		hit(a)
		var wave: Dictionary = fx.rays.back()
		check(wave.kind==148 and wave.a==Z and wave.b==R*380 and wave.radius==380 and wave.contacts==[b.p],"gun hit behind the ship only hammers the bow sector")
		check(wave.layers==10 and wave.petals==(2 if elite else 1),"hammer growth and grade snapshot")
		var hammer := p.armor*(0.624 if elite else 0.42)+(72 if elite else 48)
		check(not fx.ready(148) and a.hp==3000 and is_equal_approx(b.hp,3000-roundi(hammer)),"cone follows the bow, not gun aim")
		jump(59)
		check(not fx.ready(148),"148 still reloading")
		jump(1)
		check(fx.ready(148),"148 rearms after 60 frames")
		for stacks: int in [0,120,240,360]:
			equip([148,138],elite)
			p.layers[P.REPAIR] = stacks
			s.heading = R
			var reach := 360+mini(stacks,240)
			a.p = R*(reach+a.radius-0.25)
			b.p = R*(reach+b.radius+0.25)
			fx.terminal.hammer()
			check(a.hp<3000 and b.hp==3000,"hammer edge follows Carapace stacks")
			check(fx.rays.back().radius==reach,"hammer visuals match the capped damage radius")
		equip([149,139],elite)
		p.layers[P.ASH] = 10
		fx.terminal.trail_contact(1,Z)
		jump(61)
		fx.terminal.trail_contact(1,Z)
		check(fx.terminal.seekers.size()==1,"an interception and hit share one drift")
		for i in 15:
			jump(1)
			fx.terminal.step()
		check(is_equal_approx(a.hp,3000-roundi(p.base*(9.0 if elite else 5.5))),"ember hit")
		equip([150,140],elite)
		s.cooled = 28
		s.heat_waivers = 1
		fx.terminal.flight_step()
		check(fx.terminal.frost==30,"coolant waiver counts twice")
		p.layers[P.COOL] = 20
		hit(a)
		check(is_equal_approx(a.hp,3000-roundi(p.base*(14.4 if elite else 9.6))) and b.hp==3000,"explosion has a radius")
		s.cooled = 100
		fx.terminal.flight_step()
		hit(a)
		check(fx.terminal.frost==30,"two rings stored at most, one spent")
		equip([151,141],elite)
		s.boost_dir = R
		s.fuel_spent = 70
		fx.terminal.ignition()
		fx.terminal.flight_step()
		check(a.hp==3000 and fx.terminal.reserve==40,"a thrust cannot pay for itself")
		p.layers[P.FUEL] = 10
		fx.terminal.ignition()
		check(is_equal_approx(a.hp,3000-roundi(p.base*(19.5 if elite else 13.0))) and a.hp==b.hp and fx.terminal.reserve==20,"fuel jet length and cost")
		b.p = R*940
		var distant_hp := b.hp
		fx.terminal.ignition()
		check(b.hp==distant_hp and fx.terminal.reserve==0,"fuel jet stops before distant hull")
		equip([151,141,23],elite)
		p.layers[P.FUEL] = 300
		p.compile_stats()
		s.fuel_spent = 0
		fx.terminal.flight_step()
		check(not fx.terminal.jet_ready() and fx.terminal.reserve==0,"no jet credit for a free ignition or debt repayment")
		s.fuel_spent = 9*p.cost
		fx.terminal.flight_step()
		check(is_equal_approx(fx.terminal.reserve,9) and not fx.terminal.jet_ready(),"only the part actually paid earns credit")
		s.fuel_spent = 11*p.cost
		fx.terminal.flight_step()
		check(fx.terminal.jet_ready() and is_equal_approx(fx.terminal.reserve,20),"advanced Longburn keeps the same jet cycle at 300 layers")
		fx.terminal.ignition()
		check(not fx.terminal.jet_ready() and is_zero_approx(fx.terminal.reserve),"one stored shot pays once")
		equip([87,149,23],elite)
		check(p.active(P.ASH) and p.active(P.FUEL),"Return Arc can bridge Ember and Longburn")
		p.layers[P.FUEL] = 300
		check(is_equal_approx(run.magnitude(87),66.0 if elite else 42.0),"Return Arc scales at 300 Longburn")
		equip([154,144,169],elite)
		p.layers[P.WAVE] = 10
		d.shield = 11.99
		hit(a)
		check(fx.ready(154),"lance needs 12 shield")
		d.shield = 12
		d.safe_ticks = 173
		hit(a)
		check(d.safe_ticks==173,"a Tides spear spends shields without resetting recovery")
		var lance := p.shield*(0.9 if elite else 0.6)+(27 if elite else 18)
		check(is_equal_approx(a.hp,3000-roundi(lance)) and d.shield==6 and fx.terminal.shield_cash==0,"secondary lance is not a paid cannon round")
		equip([164,137,140,101],elite)
		p.layers[P.COOL] = 10
		p.layers[P.VOLLEY] = 3
		s.energy = p.heat-54.0
		fx.terminal.flight_step()
		check(not fx.terminal.organ_warm,"Steam Organ stays idle below 55 heat")
		s.energy = p.heat-60.0
		fx.terminal.flight_step()
		s.cooled = 19.0
		s.energy += s.cooled
		fx.terminal.flight_step()
		check(fx.cooldown.get(164,0)==lab.tick+180,"vent to 41 heat arms waves for three seconds")
		for i in 7: fx.terminal.fire(Z,R)
		check(is_equal_approx(b.hp,3000-6*roundi(p.base*(4.8 if elite else 3.2))),"six piercing waves scale with active Coolant")
		equip([164,137,140],elite)
		p.layers[P.COOL] = 120
		s.energy = p.heat*0.40
		fx.terminal.flight_step()
		s.cooled = p.heat*0.4
		s.energy += s.cooled
		fx.terminal.flight_step()
		fx.terminal.fire(Z,R)
		check(p.active(P.VOLLEY) and not p.active(P.COOL) and is_equal_approx(b.hp,3000-roundi(p.base*(3.6 if elite else 2.4))),"a Volley ship gets a base wave without a second Coolant module")
	for id: int in [146,147,148,149,150,151,154,164]:
		equip([id])
		d.shield = 40
		a.p = R*80
		s.cooled = 100
		s.fuel_spent = 100
		fx.terminal.flight_step()
		fx.terminal.ignition()
		fx.terminal.trail_contact(1,Z)
		for j in 10:
			fx.terminal.fire(Z,R)
			hit(a)
		check(a.hp==3000 and d.shield==40 and fx.terminal.shots.is_empty(),"no conversion below threshold %s"%id)

func fold_feedback() -> void:
	const HUD := Lab.Instruments
	equip([67,30,51,89,24,106])
	check(p.shield==55. and d.shield==55.,"baseline for shield spending")
	s.salvo.assign([p.base])
	for i in 27:
		fx.paid(d.fire_cost(s),true)
	check(d.shield==28 and p.layers[P.FOLD]==5 and p.shield*.5==28.0625,"pay 27 then enter updated free band")
	var label := " ".join(HUD.fold_feedback(d,fx))
	check("27 / 30" in label and "回盾后继续" in label and "附伤保留" in label,"free shots and next paid milestone")
	d.safe_ticks = 179
	fx.paid(d.fire_cost(s),true)
	check(d.shield==28 and d.safe_ticks==179 and " ".join(HUD.fold_feedback(d,fx))==label,
			"free shots neither reset regeneration nor advance Blue Flame")
	d.shield = p.shield*.5
	check(not d.free_fold_round() and d.fire_cost(s)==1 and d.safe_ticks==0,"exactly half is still paid")
	equip([67,169,30,154,144])
	s.salvo.assign([p.base])
	d.shield = 0
	d.safe_ticks = 180
	check(d.fire_cost(s)==0 and d.safe_ticks==0 and "3 秒" in " ".join(HUD.fold_feedback(d,fx)),"empty fire interrupts regeneration and explains why")
	jump(240)
	d.fire_cost(s)
	check("3 秒" not in " ".join(HUD.fold_feedback(d,fx)),"first dry-fire reminder does not repeat")
	d.shield = 25
	for i in 5: fx.paid(d.fire_cost(s),true)
	label = " ".join(HUD.fold_feedback(d,fx))
	check("5 / 6" in label and "5 / 15" in label,"independent counters for two spending listeners")
	var shield_before := d.shield
	hit(a)
	check(d.shield==shield_before-6 and " ".join(HUD.fold_feedback(d,fx))==label,"a Water Lance pays neither meter")
	fx.paid(8,false)
	d.pulse = 1
	fx.paid(d.fire_cost(s),true)
	check(" ".join(HUD.fold_feedback(d,fx))==label,"extension, heat and overdrive shots do not advance either counter")
	d.pulse = 0
	fx.paid(d.fire_cost(s),true)
	for i in 2: fx.paid(d.fire_cost(s),true)
	label = " ".join(HUD.fold_feedback(d,fx))
	check("8 / 15" in label and "冷却中 2.5" in label and fx.terminal.shield_cash==0,"cooldown blocks only the valve")
	jump(150)
	fx.paid(d.fire_cost(s),true)
	check("1 / 6" in " ".join(HUD.fold_feedback(d,fx)),"valve resumes exactly on the ready tick")
	equip([67,125,169,30],false,S.TRAIN)
	run.events.choice = [0]
	run.events.models = [67]
	s.salvo.assign([p.base])
	for i in 45: fx.paid(d.fire_cost(s),true)
	check(run.triggers_left(67)==2 and "45 / 60" in " ".join(HUD.fold_feedback(d,fx)),
			"training and parallel seat both extend the paid ammunition counter")
	equip([67,169])
	check(HUD.fold_feedback(d,fx).is_empty(),"no ammunition advice without an active Fold")

func utility() -> void:
	for elite: bool in [false,true]:
		equip([166,16,10],elite)
		check(d.hit_unit(a,a.p,-R,true,10,P.Source.MAIN),"etch contact")
		check(a.etch.stacks==(3 if elite else 2),"extra marks before the first main mark")
		fx.terminal.begin_etch(b,R)
		check(b.etch.stacks==(2 if elite else 1),"extra marks per direct hit")
		equip([169],elite)
		d.shield = 10
		fx.paid(6,false)
		fx.paid(5,true)
		check(d.shield==10,"only paid main salvos count")
		fx.paid(1,true)
		fx.paid(6,true)
		check(d.shield==(18 if elite else 14) and fx.terminal.shield_cash==0,"valve ignores shots in cooldown")

func generic() -> void:
	equip([1,2,19,47,62,53],false,S.CROSS)
	check(is_equal_approx(p.base,1.75*P.CANNON) and is_equal_approx(p.hull_bonus,0.36),"three cross-major bridges")
	equip([1,2,19,47],false,S.CROSS)
	check(p.cannon_bonus==0 and p.hull_bonus==0,"crossing requires both majors active")
	equip([146,136,147,137,148,138,149,139],false,S.FIREPOWER)
	check(is_equal_approx(p.base,1.32*P.CANNON),"four combat factions")
	equip([146,136,147,137,7,142,160,143],false,S.FIREPOWER)
	check(is_equal_approx(p.base,1.16*P.CANNON),"economy is not firepower")
	equip([1,2],true,S.BARRIER)
	check(is_equal_approx(p.base,1.18*P.CANNON) and is_equal_approx(p.armor,1.18*P.ARMOR),"low-tier elites add base gun and armor")

func flip() -> void:
	equip([1,19,46,62,68],false,S.FURNACE)
	check(fx.terminal.bonus(true)==1 and run.actions.before_flip(S.FURNACE),"no upgrade before six")
	equip([1,19,46,62,68,80],false,S.FURNACE)
	check(fx.terminal.bonus(true)==1.45 and fx.terminal.bonus(false)==1,"overload only")
	run.slots[5] = {}
	run.rebuild()
	check(not run.actions.battle(S.FURNACE) and not run.actions.before_flip(S.FURNACE),"losing the sixth pauses the upgrade without restoring the discount")
	equip([2,14,32,47,53,131],false,S.SALVAGE)
	d.ram_unit = a
	d.ramming = true
	d.style.ignition = d.style.now
	d.style.speed = 0
	var ram := p.ram(d.shield,1.2)
	check(d.style.impact(d,s,a.get_instance_id(),R) and a.hp==3000-roundi(ram*1.5),"precise ram bonus")
	equip([3,33,38,48,64,132],false,S.DELIVERY)
	d.pulse = 300
	d.shield = 0
	for j in 3: fx.terminal.overdrive()
	check(d.shield==8,"reopening without a paid interval cannot refill the delivery repair")
	check(d.pulse==660 and fx.terminal.bursts==3,"all overdrives")
	equip([10,16,34,43,65,77],false,S.ANALYSIS)
	for j in p.etch_limit(): a.etch.apply(R,p.etch_limit())
	hit(a)
	check(a.hp==3000-roundi(p.tick_damage()*p.etch_limit()*0.65),"additional mark damage")
	equip([5,11,39,44,60,134],false,S.FORECAST)
	s.drift_count = 1
	s.drift_ready = true
	s.perfect_turn = true
	lab.trail.advance(s,d,1)
	check(lab.trail.segments.size()>0 and lab.trail.segments.back().power==lab.trail.PERFECT_POWER*1.5,"perfect ignition")
	equip([6,24,30,45,61,67],false,S.PRISM)
	d.shield = 0
	for j in 6: hit(a)
	check(not fx.terminal.shield_hits and a.hp==3000,"unshielded hits excluded")
	d.shield = 2
	var paid := 0
	for j in 24:
		hit(a)
		# Live Fold layers change the bonus while the streak continues.
		if (j+1)%8==0: paid += roundi(p.attached)
		check(a.hp==3000-paid and d.shield==2+4*((j+1)/8),"eight-hit cadence %d"%(j+1))
	check(d.shield==14 and fx.terminal.shots[-S.PRISM]==3,"prism repeats instead of expiring after eight hits")

func pulse_tick(activate: bool) -> void:
	lab.tick += 1
	fx.now = lab.tick
	d._timers(s,activate)
	flight.begin()
	fx.pulse(false)

func delivery() -> void:
	equip([3,33,38,48,64,132,52,103],false,S.DELIVERY)
	d.shield = 0
	d.charge = 25
	pulse_tick(true)
	check(d.pulse==240 and d.shield==8,"25 buys two seconds, with two bonus seconds and instant rescue")
	for i in 59: pulse_tick(false)
	flight.unsettled = 7
	pulse_tick(true)
	check(d.charge==19.5 and fx.terminal.delivery_spent==12.5,"only 12.5 refunded, opening credit is independent")
	fx.reset_batch()
	d.power(5.5)
	pulse_tick(true)
	check(d.pulse==240 and d.shield==8,"new formation does not reset the repair")
	for i in 59: pulse_tick(false)
	pulse_tick(true)
	check(d.charge==12.5 and fx.terminal.delivery_spent==25,"two partial payments rearm one repair")
	d.power(12.5)
	pulse_tick(true)
	check(d.shield==16 and fx.terminal.delivery_spent==0,"only the next opening consumes that repair")
	for i in 140: pulse_tick(false)
	pulse_tick(true)
	check(not d.charge and fx.terminal.delivery_spent==25,"no refund for gift time")
	equip([3,33,38,48,64,132,52,109],false,S.DELIVERY)
	d.charge = 100
	pulse_tick(true)
	check(d.pulse==600 and d.shield==p.shield,"full-shield opening still spends the first charge")
	for i in 599: pulse_tick(false)
	pulse_tick(true)
	check(fx.lances==10 and not d.charge and fx.terminal.delivery_spent==25,"ten seconds fill the twin barrage, store only one repair")
	d.shield = 0
	d.safe_ticks = 0
	d.power(25.03)
	pulse_tick(true)
	var bubble: int = flight.bubble_until
	pulse_tick(true)
	check(is_equal_approx(d.charge,25.03-100.0/480) and d.shield==8,"no free tick or rounding credit on fractional restart")
	d.power(1)
	pulse_tick(true)
	check(d.shield==8 and flight.bubble_until==bubble,"no spare repair and no second slow field")
	equip([3,33,38,48,64,132,88,95],false,S.DELIVERY)
	d.charge = 25
	d.shield = 0
	var first := d.spawn(d.Kind.DIRECT,R*81,U*50,5,10,90)
	pulse_tick(true)
	var dial_until: int = fx.cooldown[88]
	var clear_until: int = fx.cooldown[95]
	check(not first.remaining and fx.dial_mode and d.shield==8,"first opening also triggers dial and clear")
	pulse_tick(true)
	d.power(1.)
	var second := d.spawn(d.Kind.DIRECT,R*81,U*50,5,10,90)
	pulse_tick(true)
	check(second.remaining and not fx.dial_mode and fx.cooldown[88]==dial_until and fx.cooldown[95]==clear_until
			and d.shield==8,"a short restart cannot refresh dial, clear or shield repair")
	for i in d.pulse: pulse_tick(false)
	check(d.sustaining_time and d.borrowed_ticks==1,"only borrow after using paid and bonus time")
	pulse_tick(true)
	check(not d.charge and not d.sustaining_time and fx.terminal.delivery_spent==25,"borrowed time has no refund")

func tide_and_medal() -> void:
	var r := Run.new()
	check(r.choose_strategy(S.VETERANS),"select the promotion before docking")
	r.stock_rng.seed = 576
	r.fleet_rng.seed = 94
	r.enter()
	r.slots[0] = r.card(79)
	r.slots[1] = r.card(135)
	r.slots[8] = r.card(118)
	r.rebuild()
	r.p.funds = 3
	check(r.toggle_tide() and r.use_strategy([0]) and r.p.funds==2,"medal uses a spendable credit")
	r.leave()
	check(r.gains=={79:8} and r.events.balance==2 and r.quality(79)==2,"normal Low Tide paid before the medal takes effect")
	lab.campaign = r
	lab.flow.launch(r.voyage)
	var field := lab.sector
	for i in 2:
		field.shield = 0
		lab.fx.recovery()
		field.shield = field.pacts.shield*0.5
		lab.fx.recovery()
		check(r.gains=={79:26} and r.uses[79]==2,"one elite recovery, never another launch grant")
	r.enter()
	check(r.quality(79)==1 and not r.reserving_tide(),"neither promotion nor reservation crosses a port")

func lens() -> void:
	for elite: bool in [false,true]:
		equip([166,55,10,16,34,77],false,S.ANALYSIS)
		run.slots[1].elite = elite
		run.rebuild()
		check(p.etch_limit()==(16 if elite else 14),"lens cap remains distinct from analysis requirement")
		for i in 9:
			d.hit_unit(a,a.p,R,false,10)
			var marks := mini((i+1)*2,p.etch_limit())
			var prior := a.hp
			hit(a)
			var extra := roundi(p.tick_damage()*marks*0.65*p.mark_multiplier(marks)) if marks>=10 else 0
			check(a.etch.stacks==marks and prior-a.hp==extra,"analysis reads current marks after hit %d (elite lens %s)"%[i+1,elite])
		hit(b)
		check(b.hp==3000,"another hull does not inherit the analysis threshold")
	equip([166,55,10,16,34,116],false,S.ANALYSIS)
	for i in 10: a.etch.apply(R,p.etch_limit())
	var tick := p.tick_damage()*10*p.mark_multiplier(10)
	hit(a)
	check(a.hp==3000-roundi(tick*3)-roundi(tick*.65) and not flight.eligible(116),"ten marks trigger both transcription and analysis")
	var before := a.hp
	hit(a)
	check(before-a.hp==roundi(tick*.65) and a.etch.stacks==10,"transcription cooldown does not suppress analysis or add marks")

func _ready() -> void:
	start_lab()
	fold_feedback()
	delivery()
	tide_and_medal()
	lens()
	small_pacts()
	utility()
	generic()
	flip()
	await finish_checks()
