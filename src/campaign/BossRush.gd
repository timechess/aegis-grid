extends RefCounted

# The fight index owns the shuffle and the attack bonus.
const Plan := preload("Voyage.gd")
const Rules := preload("TrialRules.gd")
const BOSSES := Plan.Stats.BOSSES
var contracts := {}
var risk := 0
var survivors := ""
var newly_collected := 0
# A self-contained copy of the winning fit. Never resolve it by row index
# on resume: the pilot may have added or removed clears in the meantime.
var loadout := {}
var cleared := 0
var order: Array[String] = []
var finished := false
var hull_at_entry := 100.0
var losses: Array[float] = []

func circuit() -> int:
	return cleared/BOSSES.size()+1

func position() -> int:
	return cleared%BOSSES.size()

func prepare_ship(run: Variant,fit: Dictionary,selection := {}) -> void:
	contracts = selection.duplicate()
	contracts.make_read_only()
	risk = Rules.risk(contracts)
	run.mode = Plan.Mode.RUSH
	run.rush = self
	run.difficulty = Plan.NORMAL
	run.rescues = 0
	# Only old trial checkpoints lack a loadout.
	if not fit.is_empty():
		loadout = fit.duplicate(true)
		run.set_bans(fit.bans)
		run.slots.assign(fit.slots.duplicate(true))
		run.slots.append_array(fit.cargo.duplicate(true))
		run.p.layers = fit.layers.duplicate()
		run.p.pieces = fit.pieces.duplicate()
		run.p.honor_mask = fit.honor_mask
		if contracts.has("confusion"):
			var keep := 0.7 if contracts.confusion==1 else 0.5
			for i: int in run.p.layers.size():
				if run.p.active(i): run.p.layers[i] = floori(run.p.layers[i]*keep)
		run.strategy = fit.strategy
		run.tactics.frame = fit.frame
		run.tactics.flipped = fit.flipped
		run.events.temporary = fit.temporary.duplicate()
	run.wave = Plan.BOSS[0]
	run.p.lock_layers = true
	run.rebuild()
	run.cache_launch(run.p.layers.duplicate())

func start(run: Variant,fit: Dictionary,selection := {}) -> bool:
	# The source needs a Hard victory. Encounter scaling still starts at Normal.
	if not is_same(fit.get("difficulty"),Plan.HARD) or not Rules.valid(selection): return false
	prepare_ship(run,fit,selection)
	next_fight(run)
	return true

func next_fight(run: Variant) -> void:
	if position()==0 and (cleared>0 or order.is_empty()):
		var bag := BOSSES.duplicate()
		order.clear()
		losses.clear()
		while not bag.is_empty():
			order.append(bag.pop_at(run.fleet_rng.randi_range(0,bag.size()-1)))
	hull_at_entry = run.transition.get("armor",run.p.armor)
	run.voyage = Plan.new(run.wave,run.fleet_rng,order[position()],null,0,cleared,{},Plan.NORMAL,Plan.Mode.RUSH)
	if contracts.has("plating"):
		run.voyage.bonus_hull = [1.0,1.5,1.8,2.2][contracts.plating]
		run.voyage.total = run.voyage.hp(run.voyage.boss_key)
	if contracts.has("barrage"): run.voyage.bonus_damage = 1.0+0.3*contracts.barrage
	finished = false

# Loadout.resolve and the strategy pass rebuild base values before each call.
# Never apply a multiplier to the archived build or the previous fight's stats.
func modify_stats(p: Variant) -> void:
	const SCALE := [1.0,0.7,0.5]
	if contracts.has("brownout"):
		var output: float = SCALE[contracts.brownout]
		p.base *= output
		p.base_trail *= output
		p.trail *= output
	if contracts.has("disrepair"):
		if p.advanced(p.RAM): p.shield -= p.ram_shield_bonus()
		p.armor *= SCALE[contracts.disrepair]
		if p.advanced(p.RAM): p.shield += p.ram_shield_bonus()
	if contracts.has("outage"): p.shield *= SCALE[contracts.outage]
	if contracts.has("last_shield"): p.shield = 1.0
	if p.active(p.FOLD): p.attached = p.shield*p.FOLD_RATIO+0.65*p.layers[p.FOLD]
	if contracts.has("suppression"): p.armor_regen = 0.0
	if contracts.has("blackout"): p.shield_regen *= 1.0-0.5*contracts.blackout

func finish(run: Variant,ship: Variant,duel: Variant) -> void:
	if finished: return
	finished = true
	losses.append(maxf(0,hull_at_entry-duel.armor))
	if duel.armor<=0: return
	cleared += 1
	if duel.trial: survivors = duel.trial.survivors
	run.capture_resources(ship,duel)
	run.transition.protection = duel.protected_ticks
