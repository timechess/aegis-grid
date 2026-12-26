extends RefCounted

const Fields := preload("StateFields.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
const Plan := preload("res://src/campaign/Voyage.gd")
# Save archives keep their versioned histories. Only in-progress voyages
# created under the current module and strategy rules can be continued.
const RULESET := 3
const STOPS := ["opening","dock","battle","won","rescue","draft","fitting","overtime","reward","breach"]
const PORT := Run.PORT_STATE
const FACTIONS := ["pieces","layers","lock_layers","promoted","honor_mask","funds","free","pay_this_wave"] + P.MODIFIERS
const CONTRACT := ["choices","history","hull","power","received","score_rate","next_funds"]
const LOGBOOK := ["bosses","dealt","taken","extra_bosses","extra_dealt","extra_taken",
	"extra_wave","awards","score","campaign_score"]
const RECEIPT := {"wave":TYPE_INT,"endless":TYPE_INT,"boss":TYPE_STRING,
	"base":TYPE_FLOAT,"rate":TYPE_FLOAT,"points":TYPE_INT}
const FORMATION := ["groups","hull_scale","hit_scale","bonus_hull","bonus_damage","received",
	"score_rate","total","id","boss_key","enhanced","endless","cleared","elite_chance"]

# Derive the expected types from the same fields that the codec restores.
# Build this once, without touching any running voyage or its RNG.
static var _types := {}

static func _init_types() -> void:
	var run := Run.new()
	var plan := Plan.new(1,RandomNumberGenerator.new())
	_types = {
		"port":Fields.types_of(run,PORT),
		"pacts":Fields.types_of(run.p,FACTIONS),
		"formation":Fields.types_of(plan,FORMATION),
		"burden":Fields.types_of(run.burden,CONTRACT),
		"ledger":Fields.types_of(run.ledger,LOGBOOK)
	}

static func _valid_rng(pair: Variant) -> bool:
	return pair is Array and pair.size()==2 and pair[0] is int and pair[1] is int

# The opener is saved after the shuffle. Later checkpoints are taken on a
# kill, before the next draw, including the shuffle at a round boundary.
static func _rush_valid(d: Dictionary) -> bool:
	if d.get("stop") not in ["battle","interval"] or d.get("run_id") is not String or d.run_id.is_empty(): return false
	if d.get("cleared") is not int or d.cleared<0 or d.get("order") is not Array: return false
	if (d.stop=="battle")!=(d.cleared==0): return false
	var bosses := Run.BossRush.BOSSES
	if d.order.size()!=bosses.size() or d.get("losses") is not Array: return false
	for key: String in bosses:
		if not d.order.has(key): return false
	if d.losses.size()!=(0 if d.cleared==0 else 1+(d.cleared-1)%bosses.size()): return false
	for loss: Variant in d.losses:
		if loss is not float or not is_finite(loss) or loss<0 or loss>100: return false
	if not _valid_rng(d.get("fleet")): return false
	if d.get("transition") is not Dictionary: return false
	var state: Dictionary = d.transition
	if d.cleared==0: return state.is_empty()
	if state.has("motion") or state.has("effects") or state.get("protection") is not int: return false
	return _valid_resources(state) and state.armor>0 and state.armor<=P.ARMOR and state.shield>=0 and state.shield<=P.SHIELD

static func _valid_resources(state: Dictionary) -> bool:
	for flag: String in ["locked","sustaining"]:
		if state.get(flag) is not bool: return false
	for stat: String in ["armor","shield","fuel","energy","charge","fuel_debt"]:
		if state.get(stat) is not float or not is_finite(state[stat]): return false
	for timer: String in ["quiet","base_ticks","bridge_ticks","pulse","duration",
			"borrowed","safe","draw","fire_cd","boost_cd","fuel_delay"]:
		if state.get(timer) is not int: return false
	return true

# Check nested data before choosing a generation. A valid checksum alone
# does not guarantee that the scene can restore a partially written model.
static func _valid_pacts(data: Variant) -> bool:
	if not Fields.matches(data,_types.pacts) or not _valid_rng(data.get("random")): return false
	if data.layers.size()!=P.NAMES.size() or data.pieces.size()!=P.NAMES.size(): return false
	for key: String in ["cannon_bonus","hull_bonus"]:
		if data.has(key) and (data[key] is not float or not is_finite(data[key])): return false
	return true

static func _valid_badge(tag: Variant) -> bool:
	return tag is int and tag>=0 and tag<P.NAMES.size()

static func _valid_item(item: Variant) -> bool:
	if item is not Dictionary or item.get("id") is not int or not Run.DATA.has(item.id): return false
	if item.get("elite") is not bool or item.get("added",[]) is not Array: return false
	if item.has("paid") and item.paid is not int: return false
	if item.has("stock") and (item.stock is not int or item.stock<0 or item.stock>(3 if item.elite else 1)): return false
	if item.id==Run.TRANSFER and not _valid_badge(item.get("badge")): return false
	for tag: Variant in item.get("added",[]):
		if not _valid_badge(tag): return false
	return true

static func _valid_slots(slots: Variant) -> bool:
	if slots is not Array or slots.size()!=18: return false
	for item: Variant in slots:
		if item is not Dictionary or (not item.is_empty() and not _valid_item(item)): return false
	return true

static func _valid_pool(pool: Variant) -> bool:
	if pool is not Dictionary: return false
	for id: int in Run.DATA:
		if pool.get(id) is not int or pool[id]<0: return false
	return true

# The same strategy state is read when restoring the current port, retrying
# a battle or rolling back to the fitting screen. Only the port owns offers.
static func _valid_orders(data: Dictionary, current := false) -> bool:
	var events: Variant = data.get("events",{})
	if events is not Dictionary or data.get("tactics",{}) is not Dictionary: return false
	for key: String in ["choice","action","temporary"]:
		if not events.has(key): continue
		if events[key] is not Array: return false
		for i: Variant in events[key]:
			if i is not int or i<0 or i>=8: return false
	if events.has("models"):
		if events.models is not Array: return false
		for n: Variant in events.models:
			if n is not int or n not in Run.DATA: return false
	var traded: Variant = data.get("tactics",{}).get("traded",{})
	if traded is not Dictionary: return false
	for j: Variant in traded:
		if j is not int or j<0 or j>=6 or not _valid_item(traded[j]): return false
		if current and (j>=data.offers.size() or data.offers[j]!=traded[j].id): return false
	return true

static func _valid_snapshot(data: Variant, berth: bool) -> bool:
	if data is not Dictionary: return false
	if data.is_empty(): return true
	if not _valid_pacts(data.get("p")) or data.get("funds") is not int or data.get("pay") is not int: return false
	for field: String in ["uses","gains","shared"]:
		if data.get(field) is not Dictionary: return false
	if not _valid_orders(data): return false
	if not berth:
		if not data.has("start_layers"): return true
		return data.start_layers is PackedInt32Array and data.start_layers.size()==P.NAMES.size()
	if data.get("free") is not int or not _valid_pool(data.get("pool")) or data.get("progress") is not Dictionary: return false
	return not data.has("slots") or _valid_slots(data.slots)

const CONTROLS := {
	"guns":preload("res://src/build/FireControl.gd").SAVE,
	"heat":preload("res://src/build/HeatDrive.gd").SAVE,
	"hull":preload("res://src/build/HullControl.gd").SAVE,
	"terminal":preload("res://src/build/TerminalControl.gd").SAVE
}

static func _valid_transition(state: Variant) -> bool:
	if state is not Dictionary: return false
	if state.is_empty(): return true
	if not _valid_resources(state): return false
	if state.has("effects"):
		var effects: Variant = state.effects
		if effects is not Dictionary or effects.get("cool") is not Dictionary or effects.get("flight") is not Dictionary or effects.get("age") is not int: return false
	if not state.has("motion"): return true
	if state.motion is not Dictionary or not state.motion.has_all(Run.MOTION) or state.get("protection") is not int: return false
	if state.get("style") is not Dictionary or not state.style.has_all(Run.STYLE): return false
	if not state.has("mods"): return true
	if state.mods is not Dictionary or not state.mods.has_all(Run.EFFECTS): return false
	if state.get("flight") is not Dictionary: return false
	for key: String in Run.TRIGGERS:
		if key!="deferred" and not state.flight.has(key): return false
	for key: String in CONTROLS:
		if key=="terminal" and not state.has(key): continue
		if state.get(key) is not Dictionary or not state[key].has_all(CONTROLS[key]): return false
	return true

static func _valid_plan(plan: Variant, wave: int) -> bool:
	if plan is not Dictionary: return false
	if wave==0: return plan.is_empty()
	if not Fields.matches(plan,_types.formation) or plan.id!=wave or plan.groups.is_empty(): return false
	if plan.boss_key!="" and plan.boss_key not in Plan.Stats.BOSSES: return false
	for group: String in plan.groups:
		if group.is_empty(): return false
		for key in group:
			if not Plan.Stats.ROWS.has(key): return false
	return true

static func _valid_mode(d: Dictionary, survival: bool) -> bool:
	if d.get("mode",Plan.Mode.STANDARD) not in [Plan.Mode.STANDARD,Plan.Mode.AUTO,Plan.Mode.SURVIVAL]: return false
	if not survival and d.stop=="reward": return false
	var auto: bool = d.get("mode")==Plan.Mode.AUTO
	if d.has("pilot_ticks") and (not auto or d.pilot_ticks is not int or d.pilot_ticks<0): return false
	if d.has("pilot_since"):
		if d.pilot_since is not int or d.pilot_since<0 or d.pilot_since>d.get("pilot_ticks",-1): return false
		if d.pilot_ticks-d.pilot_since>600: return false
	var id: Variant = d.get("strategy",0)
	if id is not int or (id!=0 and (survival or not Run.Strategy.valid(id))): return false
	if d.has("defense"):
		if survival or d.defense is not int or d.defense<1 or d.defense>Run.Strategy.limit(id): return false
		if d.stop=="rescue" or d.rescues!=0: return false
	if d.stop=="breach" and (survival or not d.has("defense")): return false
	# A loss in the last campaign battle must restore the very same shop.
	if not survival and not d.endless and d.wave==15 and d.stop in ["battle","breach"] and d.berth.is_empty(): return false
	# Standard saves from the former five-level menu are converted on load.
	var ceiling := 4 if not auto and not survival else Plan.max_level(d.mode)
	if d.get("difficulty") is not int or d.difficulty<Plan.EASY or d.difficulty>ceiling: return false
	if d.get("bans") is not Array: return false
	if survival and not d.bans.is_empty(): return false
	if not survival and not Run.Stock.valid_bans(d.bans): return false
	if survival and not Run.Survival.valid_save(d): return false
	return true

static func _valid_market(d: Dictionary) -> bool:
	if d.get("waiting") is not Array or not _valid_pool(d.pool): return false
	if not _valid_orders(d,true): return false
	if d.config.has(18) and (d.config[18] is not int or d.config[18] not in [0,1]): return false
	if d.config.has(73) and not _valid_badge(d.config[73]): return false
	# A directed module can follow its target from the ship into cargo.
	if d.config.has(137) and (d.config[137] is not int or d.config[137]<-1 or d.config[137]>=d.slots.size()): return false
	for item: Variant in d.waiting:
		if item is not Dictionary or item.get("stock") is not bool or item.get("id") is not int: return false
		if not Run.DATA.has(item.id) or Run.DATA[item.id].get("instant",false): return false
		if item.id==Run.TRANSFER and not _valid_badge(item.get("badge")): return false
	if d.offers.size()>6: return false
	for j: int in d.offers.size():
		var n: Variant = d.offers[j]
		if n==Run.TRANSFER and not _valid_badge(d.badges.get(j)): return false
		if n is not int or (n and not Run.DATA.has(n)): return false
	for task: Variant in d.pending:
		if task is not Dictionary: return false
		if task.get("type") not in [0,4,59] or task.get("choices") is not Array: return false
		if task.get("left") is not int or task.left<1 or task.left>task.choices.size(): return false
		for n: Variant in task.choices:
			if n is not int or not Run.DATA.has(n): return false
		if task.type==4 and task.has("slot"):
			if task.slot is not int or task.slot<0 or task.slot>=d.offers.size(): return false
		if task.type==59:
			var slot: Variant = task.get("slot")
			if slot is not int or slot<8 or slot>=d.slots.size() or not d.slots[slot].has("id"): return false
	return true

static func _valid_contract(entry: Variant) -> bool:
	if entry is not Dictionary: return false
	for key: String in ["id","wave","kind","grade","percent","funds","score","tag"]:
		if entry.get(key) is not int: return false
	if entry.kind not in [0,1,2] or entry.grade not in [0,1,2]: return false
	if entry.has("endless"):
		return entry.endless is int and entry.endless>0 and entry.wave==15 and entry.get("layers") is int
	if entry.wave not in Plan.Ordeals.TIER or not Run.DATA.has(entry.id): return false
	return entry.id!=Run.TRANSFER or _valid_badge(entry.tag)

static func _valid_history(d: Dictionary) -> bool:
	if not Fields.matches(d.get("burden"),_types.burden) or not Fields.matches(d.get("ledger"),_types.ledger): return false
	for award: Variant in d.ledger.awards:
		if not Fields.matches(award,RECEIPT): return false
		if award.wave<1 or award.wave>=Plan.NAMES.size() or award.endless<0: return false
		if award.boss!="" and award.boss not in Plan.Stats.BOSSES: return false
		if award.base<=0 or award.rate<=0 or award.points<=0: return false
	for entry: Variant in d.burden.history:
		if not _valid_contract(entry): return false
	if d.burden.choices.is_empty(): return true
	if d.wave==0 or d.burden.choices.size()!=3: return false
	for entry: Variant in d.burden.choices:
		if not _valid_contract(entry) or entry.wave!=d.wave or entry.has("endless")!=d.endless: return false
		if d.endless and entry.endless!=d.plan.endless: return false
	return true

static func valid(d: Dictionary) -> bool:
	if d.get("ruleset")!=RULESET: return false
	if d.get("mode")==Plan.Mode.RUSH: return _rush_valid(d)
	if _types.is_empty(): _init_types()
	if not Fields.matches(d,_types.port) or d.get("stop") not in STOPS: return false
	if d.wave<0 or d.wave>15 or d.rescues not in [0,1,2]: return false
	if d.tier<1 or d.tier>6: return false
	if not _valid_rng(d.get("fleet")) or not _valid_rng(d.get("stock")): return false
	if not _valid_pacts(d.get("p")) or not _valid_slots(d.slots) or not _valid_plan(d.get("plan"),d.wave): return false
	if not _valid_snapshot(d.get("before"),false) or not _valid_snapshot(d.get("berth"),true): return false
	if not _valid_transition(d.transition) or not _valid_history(d): return false
	var survival: bool = d.get("mode",Plan.Mode.STANDARD)==Plan.Mode.SURVIVAL
	if not _valid_mode(d,survival) or not _valid_market(d): return false
	if d.stop=="opening": return d.wave==0
	if d.wave==0 or d.schedule.size()!=Plan.BOSS.size(): return false
	for key: Variant in d.schedule:
		if key not in Plan.Stats.BOSSES: return false
	if d.stop in ["battle","rescue"] and not d.endless and d.before.is_empty(): return false
	if d.stop=="rescue" and (not d.rescues or (not survival and d.berth.is_empty())): return false
	if (d.stop in ["fitting","overtime"] or (d.stop=="won" and d.wave==15)) and d.transition.is_empty(): return false
	if d.stop=="overtime" and (not d.endless or d.burden.choices.size()!=3): return false
	if d.endless and d.stop not in ["battle","breach","overtime"]: return false
	return true
