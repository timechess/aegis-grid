extends "res://tests/fixtures/TestSuite.gd"
# Algebraic comparisons plus a real launch step for each simulated loadout.
const D := preload("res://tests/balance/DamageBudget.gd")
const Run := D.Run
const V := Run.Voyage
const P := D.P
const CASES := [[0,0],[80,0],[150,0],[200,0],[200,20],[200,40],[400,40],[500,40]]
const SWAPS := [[96,1],[63,53],[88,103],[116,65],[35,39],[51,67]]
# [route, damage card, alternate growth card]. Real slot and badges.
const CHOICES := [
	[P.HEAT,85,1],[P.HEAT,72,62],[P.HEAT,96,80],
	[P.RAM,63,53],[P.TIME,88,33],[P.TIME,52,33],[P.TIME,99,33],
	[P.ETCH,116,65],[P.FLAME,35,39],[P.FLAME,97,44],[P.FOLD,51,67]]

func supply_mix() -> void:
	var finishers := {}
	for n: int in Run.DATA:
		var d: Dictionary = Run.DATA[n]
		var tags: Array = d.tags
		var key: int = tags[0] if tags.size() else -1
		if key>=0 and key<6 and d.kind=="战力": finishers[key] = true
		if d.has("target") and d.tier<=2:
			check(d.amount*maxi(1,d.cap)<=(6 if d.tier==1 else 8),"small opener "+str(n))
	check(finishers.size()==6,"each core protocol has combat plugins")
	check(Run.DATA[87].tags==[P.FUEL,P.ASH],"ring scales with fuel and its trail can earn Ash")

func boss_rows() -> Array:
	var rows := []
	var rng := RandomNumberGenerator.new()
	for stage: int in V.BOSS:
		var v := V.new(stage,rng)
		for k: String in V.Stats.BOSSES:
			var base: Array = V.Stats.ROWS[k]
			rows.append([stage,base[V.Stats.NAME],base[V.Stats.HP],v.hp(k),v.damage(k)])
	return rows

func line(route: int) -> Dictionary:
	var rate := []
	for pair: Array in CASES:
		var r := D.build(route,pair[0],pair[1])
		check(r.p.advanced(route) and r.p.pieces[route]==6,"six pieces "+P.NAMES[route])
		var dps := D.benchmark(r,route)
		check(is_finite(dps) and (rate.is_empty() or dps>rate.back()),"stack conversion "+P.NAMES[route]+str(pair))
		rate.append(dps)
		var copy := r.p.snapshot()
		check(copy.etch_limit()==r.p.etch_limit() and copy.attached==r.p.attached and copy.shard_rank==r.p.shard_rank and copy.spark_cost==r.p.spark_cost and copy.honor_mask==r.p.honor_mask,"retry retains conversion")
	var reference := D.build(route,D.STANDARD,D.SMALL)
	var minors := []
	for t in range(6,P.NAMES.size()):
		if reference.p.active(t) and reference.p.layers[t]>0: minors.append(P.NAMES[t])
	var swap: Array = SWAPS[route]
	var replacements := []
	for layers: int in [200,300]:
		var alt := D.build(route,layers,D.SMALL,swap[0],swap[1])
		check(alt.p.advanced(route) and alt.has(swap[1]) and not alt.has(swap[0]),"one real inventory swap")
		replacements.append(D.benchmark(alt,route))
	check(replacements.front()<rate[CASES.find([200,40])],"combat module pays off at 200/40")
	return {"name":P.NAMES[route],"swap":swap,"replacements":replacements,"dps":rate,"ordinary":D.output(reference,route),
		"minors":minors,"loadout":D.Fixture.LATE[route]}

func comparison(spec: Array) -> Dictionary:
	var route: int = spec[0]
	var original: int = spec[1]
	var growth: int = spec[2]
	var cap := 0
	var gaps := []
	var gains := []
	for small: int in [0,D.SMALL]:
		var source := D.build(route,D.STANDARD,small)
		var r := D.build(route,D.STANDARD,small,original,growth)
		# The base award budget includes this build's extra triggers. Event
		# bonuses and actual activations still depend on the flight.
		cap = r.stack_value(growth,route)*r.trigger_limit(growth)
		check(source.has(original) and not source.has(growth) and r.has(growth) and not r.has(original),"distinct candidate models")
		check(r.p.advanced(route) and r.quality(growth)==1 and r.stack_target(growth)==route and cap>0,"real ordinary growth alternative")
		if growth==62: check(cap==21,"62 gets one base trigger and two elite-pair triggers")
		var target := D.benchmark(source,route)
		var base := D.benchmark(r,route)
		# A steady hot barrage never enters the recovery window. The cycle
		# model below and PowerChecks.lines cover the conditional beam.
		if original==85:
			check(is_equal_approx(target,base),"85 stays dormant outside recovery")
			continue
		check(target>base,"the steady benchmark exercises module "+str(original))
		gains.append(target/base-1.0)
		# Discrete breakpoints (sparks, extra shots) require integer layers.
		var low := D.STANDARD
		var high := P.LAYER_CAP
		while low<high:
			var mid := (low+high)>>1
			r.p.layers[route] = mid
			r.p.compile_stats()
			if D.benchmark(r,route)<target: low = mid+1
			else: high = mid
		r.p.layers[route] = low
		r.p.compile_stats()
		check(D.benchmark(r,route)>=target,"growth has a reachable numerical threshold")
		if low>D.STANDARD:
			r.p.layers[route] = low-1
			r.p.compile_stats()
			check(D.benchmark(r,route)<target,"exact first layer that matches the slot")
		gaps.append(low-D.STANDARD)
	if original==72:
		check(gaps[1]>gaps[0] and gains[1]>gains[0],"72 gains more from active Coolant than from an unstacked pact")
	var row := {"pair":[original,growth],"gaps":gaps,"gains":gains,"cap":cap}
	if original==85: row.excluded = "overheat recovery outside steady fire"
	return row

const Study := preload("res://tests/balance/CurveStudy.gd")
const Model := preload("res://tests/balance/RouteOutput.gd")

func progression() -> void:
	var r := D.Run.new()
	check(is_equal_approx(D.chain_time(r),7.3),"five 18-fuel ignitions with normal regeneration and no free refund")
	r.slots[0] = r.card(43)
	r.slots[1] = r.card(65)
	r.slots[2] = r.card(2)
	r.slots[3] = r.card(67)
	r.slots[4] = r.card(80)
	r.slots[5] = r.card(83)
	r.slots[6] = r.card(22)
	r.slots[7] = r.card(77)
	r.enter()
	# Remove the third Etch badge. Its sale effect also needs a real sale.
	r.exchange(7,8)
	r.leave()
	Study.ideal(r)
	check(r.gains.is_empty(),"no marks before activation, no sale, no off-position 2, no automatic refresh")
	r.exchange(8,7)
	Study.ideal(r)
	check(r.p.layers[P.ETCH]==22 and r.gains.size()==2 and not r.uses.has(77),"12+10 mark-based awards without a mid-wave bonus")
	Study.ideal(r)
	check(r.p.layers[P.ETCH]==22,"reapplying ideal cannot exceed per-wave caps")
	for n: int in [39,79]:
		r = Run.new()
		r.slots[0] = r.card(n)
		r.enter()
		r.p.funds = 0 # Neither a free refresh nor a paid departure.
		r.leave()
		Study.ideal(r)
		Study.ideal(r)
		check(r.uses.get(n,0)==1 and not r.flight_growth(n),"hybrid earns at most once in flight "+str(n))
	r = D.Run.new()
	r.enter()
	var neutral := Model.evaluate(r)
	r.slots[0] = r.card(85)
	r.rebuild()
	var line_ := Model.evaluate(r)
	check(is_equal_approx(line_[2],neutral[2]) and line_[1]>line_[0],"85 preserves base DPS while gaining penetration")
	r.slots[1] = r.card(122)
	r.p.layers[P.AIM] = D.SMALL
	r.rebuild()
	var recovery := Model.evaluate(r)
	r.slots[0] = r.card(1)
	r.rebuild()
	check(r.p.active(P.AIM) and recovery[2]>Model.evaluate(r)[2],"85 gains Aim damage in the recovery window")
	r = D.Run.new()
	r.enter()
	for i in 3: r.slots[i] = r.card([75,91,2][i])
	r.rebuild()
	var shock := Model.impact_wave(r)
	var ram := Model.evaluate(r)
	check(shock>0 and is_equal_approx(ram[5],D.rams(r)+shock) and is_equal_approx(ram[1]-ram[0],3*shock),"75 counts one boss, extra victims only in lane DPS")
	for t in 6:
		r = D.build(t,200,40)
		var live := r.p
		var layers := r.p.layers.duplicate()
		var result := Model.evaluate(r)
		var without := Model.no_minor(r)
		check(r.p==live and r.p.layers==layers and without>0,"sensitivity snapshot cannot bleed into a shop")
		check(is_equal_approx(result[0],result[2]+result[3]+result[4]+result[5]) and result[1]>=result[0],"DPS components and extra hulls "+str(t))
		if t==P.ETCH:
			var marks := r.p.etch_limit()
			var expected := (r.p.tick_damage()*marks*(2.0+3.0/2.0)+D.FX.Etch.quake_value(r,marks,r.p.shot(false)))*r.p.mark_multiplier(marks)
			check(is_equal_approx(result[4],expected),"natural tick and hit-triggered marks counted exactly once")

const Specialist := preload("res://tests/balance/RouteBuyer.gd")

func stocked(models: Array, start := 0) -> Run:
	var r := Run.new()
	for i in models.size():
		var n: int = models[i]
		if not n: continue
		r.slots[start+i] = r.card(n)
		r.pool[n] -= 1
	r.rebuild()
	return r

func return_arc_output() -> void:
	var comet := stocked([39,60,78])
	var arc := stocked([39,60,78,87])
	for r: Run in [comet,arc]:
		r.p.layers[P.FLAME] = 100
		r.p.compile_stats()
	var extra: float = Model.evaluate(arc)[3]-Model.evaluate(comet)[3]
	check(is_equal_approx(extra,120.0/Model.cd(87)),"87 adds base trail DPS even when the wake is a flame stream")

func conversion_output() -> void:
	var cards := [39,60,78,97,120,134]
	var plain := stocked(cards)
	var modules := stocked(cards+[35,93])
	for layers: int in [0,100,300]:
		for r: Run in [plain,modules]:
			r.p.layers[P.FLAME] = layers
			r.p.compile_stats()
		var expected := 12.0*2+75.0/Model.TURN
		check(is_equal_approx(Model.evaluate(modules)[3]-Model.evaluate(plain)[3],expected),"35 and 93 exclude Comet in the route model")
		check(is_equal_approx(D.flames(modules,false)-D.flames(plain,false),expected),"35 and 93 exclude Comet in the reference loadout")
	var gun := stocked([85,96,100,126,107,90,19,101])
	gun.p.layers.fill(100)
	gun.p.compile_stats()
	var state := Model.drive(gun)
	state.peak = 1.0
	state.hot = 1.0
	state.on = 0.0
	state.firing = 1.0
	var output := Model.guns(gun,state)
	var shot := gun.p.shot(false,1.0)
	var hz := P.BASE_HZ*gun.p.fire_rate(false,1.0)*0.5
	check(is_equal_approx(output[2],hz) and is_equal_approx(output[3],shot),"85 halves cadence and leaves 90 on the original packet")
	var impact := shot*gun.magnitude(85)
	var expected := hz*impact*(1+4.5/10)+shot*(gun.magnitude(96)/65+gun.magnitude(100)/120)
	expected += hz*(shot+gun.p.shot(false))*0.5*gun.magnitude(126)/5
	check(is_equal_approx(output[0],expected),"only direct laser and 107 inherit conversion damage")

func wing_output() -> void:
	var r := stocked([74,88,99,52])
	r.p.layers[P.TIME] = 358
	r.p.layers[P.VOLLEY] = 105
	r.p.compile_stats()
	var cold := r.p.shot(false)*1.4
	var rapid := (r.p.shot(false)+r.p.shot(true))*0.7
	check(is_equal_approx(Model.wing_burst(r,0,0,600,1),2*rapid+58*cold),"74 one boosted pair before overdrive expires")
	check(is_equal_approx(Model.wing_burst(r,0,0,600,180),104*rapid),"74 full overdrive keeps the entire rate bonus")
	var state := Model.drive(r)
	var with_wings := Model.guns(r,state)
	var estimate := Model.wing_dps(r,state)
	r.owners.erase(74)
	var without := Model.guns(r,state)
	check(estimate>0 and is_equal_approx(with_wings[0]-without[0],estimate) and with_wings.slice(1)==without.slice(1),"74 adds only its own damage, no gun contacts")

func specialist_ledger() -> void:
	var r := stocked([14,86,0,0,28],4)
	var buyer := Specialist.new(r,P.RAM)
	buyer.trace = true
	buyer.liquidate(8)
	check(r.at(4)==14 and r.at(5)==86 and not r.at(8) and r.p.funds==1,
		"selling a stored voucher never displaces either shield socket")
	buyer.liquidate(17)
	check(buyer.sales==1 and buyer.journal==[["sell",28,1]] and Study.inspect(r)=="",
		"only successful sales enter the ledger")

	r = stocked([14],8)
	r.burden.choices.append({"id":1})
	buyer = Specialist.new(r,P.HEAT)
	check(not buyer.liquidate(8) and not buyer.restock() and not buyer.actions and r.at(8)==14,
		"a locked port never records a sale or refresh")
	r = Run.new()
	r.stock_rng.seed = 2404
	r.pool[1] = 0
	r.pending.append({"type":0,"choices":[1],"left":1})
	buyer = Specialist.new(r,P.HEAT)
	buyer.trace = true
	buyer.resolve()
	check(r.pending.is_empty() and buyer.journal.size()==1 and buyer.journal[0][1]!=1 and r.at(8)==buyer.journal[0][1],
		"a replacement discovery records only the delivered card")

	r = stocked([1])
	r.wave = 1
	r.reward(Run.TRANSFER,true,P.RAM)
	buyer = Specialist.new(r,P.HEAT)
	buyer.trace = true
	buyer.shop()
	check(r.belongs(0,P.RAM) and buyer.issued==[[1,P.RAM]] and buyer.journal==[["transfer",P.RAM,0]],
		"a carried credential is recorded on the visit that spends it")

	r = stocked([1,19,85])
	r.wave = 7
	r.tier = 4
	r.stock_rng.seed = 20261222
	r.p.funds = 7
	r.offers.assign([82])
	r.pool[82] -= 1
	buyer = Specialist.new(r,P.HEAT)
	buyer.trace = true
	buyer.shop()
	var buys := buyer.journal.filter(func(entry: Array) -> bool: return entry[0]=="buy")
	check(r.uses.get(82,0)==1 and not buys.is_empty() and buys.size()==buyer.purchases and buys.front()[1]==82,
		"a directed purchase counts in both the ledger and the trace")

	r = stocked([28,1,2,3,5,6,7,8,10,11],8)
	buyer = Specialist.new(r,P.HEAT)
	buyer.remember()
	buyer.use_token(8)
	check(r.at(8)!=28 and r.normals(r.at(8)).size()==2 and Study.inspect(r)=="",
		"a copy replaces its voucher even in full cargo")

func specialist_requirements() -> void:
	for models: Array in [[1,19,57,146,106,81,112,76,150],[1,19,85,46,62,57,146,106,112]]:
		var run := stocked(models)
		run.wave = 14
		var tier := run.p.count_for(P.HEAT)
		Specialist.new(run,P.HEAT).fit(true)
		check(run.p.count_for(P.HEAT)==tier and run.has(57),"one Honor badge preserves a major tier "+str(tier))

	var r := stocked([14,14],8)
	r.wave = 6
	var buyer := Specialist.new(r,P.HEAT)
	buyer.remember()
	check(buyer.market_value(22)<0,"duplicate cargo cannot meet the three-model launch condition")
	r = stocked([14,7],8)
	r.wave = 6
	buyer = Specialist.new(r,P.HEAT)
	buyer.remember()
	check(buyer.market_value(22)>0,"22 completes a set of three cargo models")
	r.reward(22)
	r.leave()
	check(r.uses.get(22,0)==1,"the predicted cargo activation occurs on departure")

	r = stocked([62,19,1])
	buyer = Specialist.new(r,P.HEAT)
	var prices := []
	for parts in 3:
		if parts:
			r.slots[parts].elite = true
			r.pool[r.at(parts)] -= 2
		r.rebuild()
		buyer.remember()
		prices.append(buyer.utility(62,false))
	check(prices[1]>prices[0] and is_equal_approx(prices[1]-prices[0],prices[2]-prices[1]),
		"each equipped elite pair adds one trigger to the base value of 62")

# A bridge test, not a survival trial: open every real dock, use the
# specialist's purchases, launch the real sector and execute a flight step.
# Then credit the ideal trigger budget and move to the next rest without
# playing the whole encounter or writing a win to the game.
func port_to_sector() -> void:
	var lab := preload("res://src/app/Game.gd").new()
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)
	lab.flow.title()
	for t in 6:
		var r := Run.new()
		var banned := range(6)
		banned.erase(t)
		r.set_bans(banned.slice(0,3)+[7,8,12,16])
		var buyer := Specialist.new(r,t)
		lab.campaign = r
		for w in range(1,16):
			var start := r.p.layers[t]
			lab.flow.rest()
			var dock := lab.flow.dock
			dock.arrival.finish()
			buyer.shop()
			check(dock.r==r and Study.inspect(r)=="" and buyer.route==t and r.wave==w,"legal port "+str(t)+"/"+str(w))
			if w not in Run.Voyage.BOSS: check(not buyer.swaps,"no early boss swap")
			var ids := r.slots.duplicate(true)
			dock.execute("launch")
			check(lab.stage_id==w and lab.ship.pacts==r.p and lab.sector.pacts==r.p and lab.fx.r==r,"real sector uses exactly one live pact set")
			for i in 8:
				if ids[i].is_empty(): continue
				ids[i].sortie = w
				ids[i].position = i
			check(r.slots==ids and r.p.layers==r.before.p.layers and r.uses==r.before.uses,"only departure metadata changes on launch")
			lab.waiting = false
			lab.advance(Vector2.ZERO,Vector2.RIGHT,false,Vector2.ZERO)
			Study.ideal(r)
			check(r.p.layers[t]>=start and r.p.funds>=0 and Study.inspect(r)=="","legal wave awards "+str(w))
			if w in r.burden.TIER: check(buyer.reward() and Study.inspect(r)=="","real draft after boss "+str(w))
		lab.flow.title()

func _ready() -> void:
	supply_mix()
	return_arc_output()
	conversion_output()
	wing_output()
	specialist_ledger()
	specialist_requirements()
	port_to_sector()
	progression()
	var bosses := boss_rows()
	var rows := []
	for route in 6: rows.append(line(route))
	var choices := []
	for spec: Array in CHOICES: choices.append(comparison(spec))
	print("BUDGET,",JSON.stringify({"choices":choices,"hulls":bosses,"loads":rows,"cases":CASES}))
	finish_suite()
