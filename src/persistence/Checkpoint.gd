extends RefCounted

# Only plain Variants enter the save file. Never serialize scene objects,
# cached owner maps or scripts. Rebuild all derived stats after restoration.
const Fields := preload("StateFields.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
const Plan := preload("res://src/campaign/Voyage.gd")
const Schema := preload("CheckpointSchema.gd")
const RULESET := Schema.RULESET

static func valid(data: Dictionary) -> bool:
	return Schema.valid(data)

static func seed_of(rng: RandomNumberGenerator) -> Array:
	return [rng.seed,rng.state]

static func rewind_rng(rng: RandomNumberGenerator, pair: Array) -> void:
	rng.seed = pair[0]
	rng.state = pair[1]

static func pack_pacts(p: P) -> Dictionary:
	var value := Fields.capture(p,Schema.FACTIONS)
	value.cannon_bonus = p.cannon_bonus
	value.hull_bonus = p.hull_bonus
	value.random = seed_of(p.rng)
	return value

static func restore_pacts(data: Dictionary) -> P:
	var p := P.new()
	Fields.restore(p,data,Schema.FACTIONS)
	p.cannon_bonus = data.get("cannon_bonus",0.0)
	p.hull_bonus = data.get("hull_bonus",0.0)
	rewind_rng(p.rng,data.random)
	p.compile_stats()
	return p

static func snapshot(value: Dictionary) -> Dictionary:
	if value.is_empty(): return {}
	var out := value.duplicate(true)
	out.p = pack_pacts(value.p)
	return out

static func capture(run: Run, stop: String) -> Dictionary:
	if run.rush:
		assert(not run.rush.practice and stop==("interval" if run.rush.finished else "battle"))
		return {"ruleset":RULESET,"mode":run.mode,"run_id":run.run_id,"stop":stop,"fleet":seed_of(run.fleet_rng),
			"cleared":run.rush.cleared,"order":run.rush.order.duplicate(),"losses":run.rush.losses.duplicate(),
			"transition":run.transition.duplicate(true)}
	assert(stop in Schema.STOPS)
	var result := Fields.capture(run,Schema.PORT)
	# Older readers of ruleset 3 require these retired shelf fields.
	result.keep = []
	result.orders = []
	result.stop = stop
	result.ruleset = RULESET
	result.strategy = run.strategy
	result.tactics = run.tactics.duplicate(true)
	result.events = run.events.duplicate(true)
	if run.mode!=Plan.Mode.STANDARD: result.mode = run.mode
	if run.uses_defense() and (run.strategy or run.wave): result.defense = run.defense
	if run.mode==Plan.Mode.AUTO:
		result.pilot_ticks = run.pilot_ticks
		result.pilot_since = run.pilot_since
	if run.survival:
		result.rewards = run.survival.choices.duplicate(true)
	result.difficulty = run.difficulty
	result.waiting = run.waiting.duplicate(true)
	result.p = pack_pacts(run.p)
	result.fleet = seed_of(run.fleet_rng)
	result.stock = seed_of(run.stock_rng)
	result.bans = run.bans.duplicate()
	result.burden = Fields.capture(run.burden,Schema.CONTRACT)
	result.ledger = Fields.capture(run.ledger,Schema.LOGBOOK)
	result.berth = snapshot(run.berth)
	result.before = snapshot(run.before)
	result.plan = Fields.capture(run.voyage,Schema.FORMATION) if run.voyage else {}
	return result

# Only call after validation. Keep the original formation, contracts and RNG.
static func migrate_level(data: Dictionary) -> void:
	if data.get("mode",Plan.Mode.STANDARD)!=Plan.Mode.STANDARD or data.difficulty<=Plan.HARD: return
	data.difficulty = Plan.HARD
	if not data.wave: return
	var plan := Plan.new(1,RandomNumberGenerator.new())
	Fields.restore(plan,data.plan,Schema.FORMATION)
	plan.difficulty = Plan.HARD
	plan.hull_scale = Plan.HULL_CURVE[plan.id]
	if plan.endless: plan.hull_scale *= 1.0+0.18*plan.cleared+0.012*plan.cleared*plan.cleared
	plan.hit_scale = plan.campaign_damage()
	plan.total = 0
	for group in plan.groups: plan.total += plan.strength(group)
	data.plan = Fields.capture(plan,Schema.FORMATION)

static func restore(saved: Dictionary) -> Run:
	if not valid(saved): return null
	var data := saved.duplicate(true)
	migrate_level(data)
	var run := Run.new()
	run.mode = data.get("mode",Plan.Mode.STANDARD)
	if run.mode==Plan.Mode.RUSH:
		var rush := Run.BossRush.new()
		rush.prepare_ship(run)
		run.run_id = data.run_id
		run.transition = data.transition
		rewind_rng(run.fleet_rng,data.fleet)
		rush.cleared = data.cleared
		rush.order.assign(data.order)
		rush.losses.assign(data.losses)
		rush.next_fight(run)
		return run
	if run.mode==Plan.Mode.SURVIVAL:
		run.survival = Run.Survival.new()
		run.survival.choices.assign(data.rewards)
	else:
		run.set_bans(data.bans)
	Fields.restore(run,data,Schema.PORT)
	run.strategy = data.get("strategy",0)
	run.tactics = data.get("tactics",{})
	run.events = data.get("events",{})
	if run.mode==Plan.Mode.AUTO:
		run.pilot_ticks = data.get("pilot_ticks",0)
		run.pilot_since = data.get("pilot_since",run.pilot_ticks)
	if run.uses_defense():
		if run.wave or run.strategy:
			run.defense = data.get("defense",Run.Strategy.limit(run.strategy))
		run.rescues = 0
	run.difficulty = data.difficulty
	run.waiting.assign(data.waiting)
	Fields.restore(run.burden,data.burden,Schema.CONTRACT)
	Fields.restore(run.ledger,data.ledger,Schema.LOGBOOK)
	run.p = restore_pacts(data.p)
	# The whole checkpoint was detached before migration. Rehydrate the
	# two rollback snapshots in that private copy, including their RNGs.
	run.berth = data.berth
	run.before = data.before
	if not run.berth.is_empty(): run.berth.p = restore_pacts(run.berth.p)
	if not run.before.is_empty(): run.before.p = restore_pacts(run.before.p)
	if data.wave:
		# No calls into either live generator when rebuilding a saved wave.
		run.voyage = Plan.new(1,RandomNumberGenerator.new())
		Fields.restore(run.voyage,data.plan,Schema.FORMATION)
		run.voyage.difficulty = run.difficulty
		run.voyage.mode = run.mode
	rewind_rng(run.stock_rng,data.stock)
	rewind_rng(run.fleet_rng,data.fleet)
	run.rebuild()
	run.refresh_discovery()
	return run
