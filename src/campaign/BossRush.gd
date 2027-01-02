extends RefCounted

# The fight index owns the shuffle and the attack bonus.
const Plan := preload("Voyage.gd")
const BOSSES := Plan.Stats.BOSSES
# A self-contained copy of the winning fit. Never resolve it by row index
# on resume: the pilot may have added or removed clears in the meantime.
var loadout := {}
var cleared := 0
var order: Array[String] = []
var practice := false
var finished := false
var hull_at_entry := 100.0
var losses: Array[float] = []

func circuit() -> int:
	return cleared/BOSSES.size()+1

func position() -> int:
	return cleared%BOSSES.size()

func prepare_ship(run: Variant,fit: Dictionary) -> void:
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
		run.strategy = fit.strategy
		run.tactics.frame = fit.frame
		run.tactics.flipped = fit.flipped
		run.events.temporary = fit.temporary.duplicate()
	run.wave = Plan.BOSS[0]
	run.p.lock_layers = true
	run.rebuild()
	run.cache_launch(run.p.layers.duplicate())

func start(run: Variant,fit: Dictionary,opponent := "",wins := 0) -> bool:
	# The source needs a Hard victory. Encounter scaling still starts at Normal.
	if not is_same(fit.get("difficulty"),Plan.HARD): return false
	prepare_ship(run,fit)
	practice = opponent in BOSSES
	if practice:
		cleared = maxi(0,wins)
		order.append(opponent)
	next_fight(run)
	return true

func next_fight(run: Variant) -> void:
	if position()==0 and not practice and (cleared>0 or order.is_empty()):
		var bag := BOSSES.duplicate()
		order.clear()
		losses.clear()
		while not bag.is_empty():
			order.append(bag.pop_at(run.fleet_rng.randi_range(0,bag.size()-1)))
	hull_at_entry = run.transition.get("armor",run.p.armor)
	run.voyage = Plan.new(run.wave,run.fleet_rng,order[0 if practice else position()],null,0,cleared,{},Plan.NORMAL,Plan.Mode.RUSH)
	finished = false

func finish(run: Variant,ship: Variant,duel: Variant) -> void:
	if finished: return
	finished = true
	losses.append(maxf(0,hull_at_entry-duel.armor))
	if duel.armor<=0 or practice: return
	cleared += 1
	run.capture_resources(ship,duel)
	run.transition.protection = duel.protected_ticks
