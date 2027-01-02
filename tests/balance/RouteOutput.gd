extends RefCounted
# Expected raw damage before target resistance, per owned build. This file
# contains only arithmetic; it never creates a flight scene or grants a stack.
const Mod := preload("res://src/build/ModuleRules.gd")
const Budget := preload("DamageBudget.gd")
const Run := Budget.Run
const P := Run.P
const FX := Budget.FX
const Ship := Budget.Flight
const Trail := Budget.Trail
const Style := Budget.Style
const Duel := preload("res://src/combat/Duel.gd")
const TURN := Budget.TURN
const HORIZON := 24.0

static func cd(n: int) -> float:
	return Run.DATA[n].cd/60.0

static func drive(r: Run) -> Dictionary:
	var p := r.p
	var red := p.active(P.HEAT)
	var capacity := floori(p.heat/Ship.SHOT_HEAT)
	var cap := P.heat_threshold(p.fuse_rank)*p.heat/Ship.SHOT_HEAT
	var warmup := mini(capacity,ceili(cap)) if red else capacity
	# Shot power is linear. Average the actual pre-shot heat samples,
	# then estimate phase length from the mean cadence.
	var power := (warmup-1)*0.5/cap if red else 0.0
	var cold_hz := P.BASE_HZ*p.fire_rate(false,power)
	var hot_hz := Budget.rate(p,false,red)
	var ramp := warmup/(1.0-p.no_heat)/cold_hz
	var hot := (capacity-warmup)/(1.0-p.no_heat)/hot_hz
	var down := FX.lock_duration(r)/60.0
	var peak := 1.0
	var condensed := 0.0
	var sustain := 0.0
	if p.advanced(P.HEAT):
		var budget := p.armor-1.0+(0.0 if p.active(P.FOLD) else p.shield)
		sustain = minf(maxf(0,HORIZON-ramp-hot),maxf(0,budget)/P.HEAT_DRAIN)
		hot += sustain
		down = minf(down,maxf(0,HORIZON-ramp-hot))
	elif not red and r.has(101):
		# Deliberately stop at 75 heat, resume at 45. A locked cooldown
		# cannot charge this beam and full-heat effects no longer proc.
		var vent := Ship.ANNEAL_AT-Ship.VENT_AT
		ramp = (vent/Ship.SHOT_HEAT)/(1.0-p.no_heat)/cold_hz
		down = Ship.COOL_WAIT/60.0+vent/(Ship.COOL_RATE*(1.0+p.cooling_bonus()))
		peak = 0.0
		condensed = 1.0
	var cycle := ramp+hot+down
	var hot_fraction := hot/(ramp+hot)
	var off_hz := (ramp*cold_hz+hot*hot_hz)/cycle
	var gain := off_hz*(P.TIME_PER_HIT if p.active(P.TIME) else Duel.HIT_CHARGE)+Duel.DRIFT_CHARGE/TURN
	var charge := 100.0
	if r.has(103) and r.wave not in Run.Voyage.BOSS:
		# One batch-start bonus per reference interval. Additional batches
		# and all sources of energy during a pulse are excluded.
		charge -= Mod.opening_charge(r.quality(103))*Mod.OPENING_HITS
	var pulse := p.duration/60.0
	if p.advanced(P.TIME):
		var available := p.shield+p.armor-1.0
		available -= sustain*P.HEAT_DRAIN
		pulse += clampf(available/P.TIME_DRAIN,0.0,P.TIME_LIMIT/60.0)
	var period := charge/gain+pulse
	var duty := pulse/period
	return {"power":power,"hot":hot_fraction,"on":duty,"firing":(1.0-duty)*(ramp+hot)/cycle,
		"pulse":pulse,"period":period,"peak":(1.0-duty)*peak/cycle,"vent":(1-duty)*condensed/cycle}

# Sample full banks at different points in the overdrive cycle. Redline
# uses the same warmup and peak weights as the primary gun estimate.
const WING_SAMPLES := 12

static func wing_burst(r: Run, power: float, phase: int, period: int, pulse: int) -> float:
	var p := r.p
	var rank := r.quality(74)
	var normal := Mod.wing_damage(p,rank,false,power)
	var rapid := Mod.wing_damage(p,rank,true,power)
	var slow := P.BASE_HZ*p.fire_rate(false,power)/60.0
	var fast := P.BASE_HZ*p.fire_rate(true,power)/60.0
	var clock := 1.0
	var total := 0.0
	for tick in Mod.WING_LIMIT*60:
		var boosted := (phase+tick)%period<pulse
		while clock>=1.0:
			total += 2.0*(rapid if boosted else normal)
			clock -= 1.0
		clock += fast if boosted else slow
	return total

static func wing_dps(r: Run, state: Dictionary) -> float:
	var firing: float = state.on+state.firing
	if firing<=0: return 0.0
	var period := maxi(1,roundi(state.period*60))
	var pulse := roundi(state.pulse*60)
	# The first pair fires on the last tick of the release delay.
	var charge := Mod.WING_LIMIT*Mod.WING_CHARGE/firing
	var cycle := charge+Mod.WING_DELAY-1+Mod.WING_LIMIT*60
	var total := 0.0
	for i in WING_SAMPLES:
		var phase := roundi(i*float(period)/WING_SAMPLES)
		if state.hot<1: total += (1.0-state.hot)*wing_burst(r,state.power,phase,period,pulse)
		if state.hot>0: total += state.hot*wing_burst(r,1.0,phase,period,pulse)
	return total*60.0/(cycle*WING_SAMPLES)

# One target receives each packet once. Secondary-target effects belong
# exclusively to the lane column. The direct bonus does not crit or relay.
static func guns(r: Run, state: Dictionary) -> Array:
	var p := r.p
	var direct := 0.0
	var other := 0.0
	var hits := 0.0
	var gun_total := 0.0
	var pierce := minf(1.0,state.peak*Run.DATA[85].duration/60.0) if r.has(85) else 0.0
	var anneal := minf(1.0-pierce,3.0*state.vent) if r.has(101) else 0.0
	var beams := pierce*0.5*r.magnitude(85) if pierce else 0.0
	if anneal: beams += anneal*r.magnitude(101)
	var impact := 1.0-pierce-anneal+beams
	for rapid: bool in [false,true]:
		for hot: bool in [false,true]:
			var share: float = (state.on if rapid else state.firing)*(state.hot if hot else 1.0-state.hot)
			if share<=0: continue
			var power: float = 1.0 if hot else state.power
			var hz := P.BASE_HZ*p.fire_rate(rapid,power)
			var shot := p.shot(rapid,power)
			# Only the direct hit and #107 use converted damage. Shot-based
			# effects see the slower #85 cadence and the original cannon packet.
			var mult := p.SIDE_RATIO*p.extra+p.sparks(hot)*p.spark_ratio()
			other += share*hz*shot*beams
			var strike := 1.0+p.crit
			if hot and r.has(107): strike += Mod.piston_ratio(r.quality(107))/Mod.PISTON_INTERVAL
			direct += share*hz*shot*impact*strike
			hz *= 1.0-0.5*pierce
			gun_total += share*hz*shot
			if r.effect_enabled(41): mult += p.SIDE_RATIO*r.magnitude(41)*minf(1.0,Run.DATA[41].duration/(60.0*TURN))
			if hot and r.has(96): mult += r.magnitude(96)*0.01*minf(1.0,1.0/(hz*0.65))
			if r.has(126): direct += share*hz*Mod.lance_damage(r.p,r.quality(126),shot,p.bridge_power() if rapid else 0.0)/Mod.LANCE_INTERVAL
			if rapid and r.has(99): mult += r.magnitude(99)*0.05/hz
			var shield := p.attached
			if r.has(51) and p.active(P.FOLD): shield *= 1+Mod.well_bonus(r.p,r.quality(51))
			direct += share*hz*(shot*mult+shield)
			if r.has(100): direct += share*minf(hz,1/cd(100))*shot*r.magnitude(100)/100
			if r.has(89): other += share*hz*(p.base+p.attached)*r.magnitude(89)/100
			hits += hz*share
	if r.has(74): direct += wing_dps(r,state)
	if r.has(52):
		direct += (r.p.shot(true)*r.magnitude(52))*FX.discharge_count(r,roundi(state.pulse*60.0))/state.period
	if r.has(104) and p.active(P.ETCH): other += p.shot(false)*r.magnitude(104)*4*hits/10.0
	return [direct,other,hits,gun_total/hits if hits>0 else p.base]

static func dots(r: Run, hz: float, wake_hits: float, shot: float) -> float:
	var p := r.p
	if not p.active(P.ETCH): return FX.Etch.quake_value(r,0,shot)*6/cd(90) if r.has(90) else 0.0
	var stacks := float(p.etch_limit())
	var stamps := 0.0
	if r.has(116): stamps += stacks*Mod.etch_repeats(r.quality(116))*minf(hz,1/cd(116))
	var quake := FX.Etch.quake_value(r,roundi(stacks),shot)*6/cd(90) if r.has(90) else 0.0
	if r.has(71): stamps += 8*r.quality(71)*stacks*minf(wake_hits,1/cd(71))
	return p.tick_damage()*(stacks*60.0/P.BASE_INTERVAL+stamps)+quake

static func impact_wave(r: Run) -> float:
	var p := r.p
	if not r.has(75) or not p.active(P.RAM): return 0.0
	var first := p.ram(p.shield,Style.impact_scale(1000,true,1,false))
	return first*Mod.impact_ratio(r.quality(75))/maxf(Budget.chain_time(r),cd(75))

static func rams(r: Run) -> float:
	if not r.p.active(P.RAM): return 0.0
	return Budget.rams(r)+impact_wave(r)

static func evaluate(r: Run) -> Array:
	var p := r.p
	var state := drive(r)
	var main := guns(r,state)
	var hz: float = main[2]
	var jet := p.active(P.FLAME)
	var ticks := 60.0/Trail.Rules.HIT_INTERVAL
	# One trail segment, no double-counting overlapping clouds. A normal
	# drift contacts the target once, a perfect jet keeps contact to its cap.
	var wake_hits := ticks if jet else 1.0/TURN
	var stream := p.trail*wake_hits*(Trail.PERFECT_POWER+Trail.Rules.NOVA/4.0 if jet else 1.0)
	stream += Budget.trail_procs(r,hz)
	if r.has(87): stream += p.base_trail*r.magnitude(87)/cd(87)
	if r.has(97):
		stream += FX.Exhaust.nova_damage(r)*wake_hits/ceili(cd(97)*wake_hits)
	var dot := dots(r,hz,wake_hits,main[3])
	var contacts := rams(r)
	var solo: float = main[0]+stream+dot+contacts
	# Single-target damage includes the victim once. Three neighbours
	# only contribute to the lane estimate.
	var extra: float = main[1]+3.0*impact_wave(r)
	if r.has(108): extra += p.shield*Mod.anchor_ratio(r.quality(108))/maxf(cd(108),Budget.chain_time(r))
	if r.has(98): extra += p.shield*Mod.thunder_ratio(r.quality(98))*5/cd(98)
	var amp := 1.0
	if r.has(88): amp += r.magnitude(88)/100*minf(8.0,state.pulse+4.0)/state.period
	amp += p.mark_multiplier(p.etch_limit())-1.0
	return [solo*amp,(solo+extra)*amp,main[0]*amp,stream*amp,dot*amp,contacts*amp]

# Sensitivity only. Keep the active pieces, promotions, modules and
# major-layer counts. Never feed this snapshot into the next shop.
static func no_minor(r: Run) -> float:
	var live := r.p
	r.p = live.snapshot()
	for t in range(6,18): r.p.layers[t] = 0
	r.p.compile_stats()
	var dps: float = evaluate(r)[0]
	r.p = live
	return dps
