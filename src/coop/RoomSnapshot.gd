extends RefCounted

# Room is the captain's writer. Validate a complete snapshot here before
# replacing the state and deadline of a replica or a future captain.
const Rules := preload("Routes.gd")
const Stats := Rules.Stats
const Parts := preload("res://src/enemies/BossParts.gd")
const Plans := preload("res://src/build/Strategies.gd")
const Voyage := Rules.Voyage
const PICKS := ["module","bounty"]
const STAGES := ["lobby","strategy","dock","battle","boss","relay_intro","relay","report","module","bounty","end"]

static func member(p: Dictionary) -> Dictionary:
	return {"name":p.name,"strategy":p.strategy,"frame":p.frame,"life":p.life}

static func _valid_roster(state: Dictionary) -> bool:
	var roster: Variant = state.report.roster
	if not state.win or state.stage!="end" or state.wave!=15 or not roster is Dictionary: return false
	if roster.size()>Rules.CAPACITY or not roster.has_all(state.order): return false
	for id: Variant in roster:
		if not id is int or id<1 or id>Rules.CAPACITY: return false
		var p: Variant = roster[id]
		if not p is Dictionary or p.get("name") is not String: return false
		if p.get("strategy") is not int or not Plans.valid(p.strategy): return false
		if p.get("frame") is not int or p.frame<0 or p.frame>3: return false
		if p.get("life") is not int or p.life<0 or p.life>Plans.limit(p.strategy): return false
		if state.pilots.has(id) and p!=member(state.pilots[id]): return false
	return true

static func readable(state: Dictionary, me: int) -> bool:
	if state.get("auto") is not bool or state.get("difficulty") is not int: return false
	if state.difficulty<Voyage.EASY or state.difficulty>Voyage.HARD: return false
	if state.get("id") is not String or state.get("win") is not bool: return false
	if state.get("stage") is not String or state.stage not in STAGES: return false
	for key: String in ["host","term","rev","seq","wave","pilot","crew","rng"]:
		if not state.get(key) is int: return false
	for key: String in ["pilots","lanes","ships","core","wounds","draft","gifts","contracts","report"]:
		if not state.get(key) is Dictionary: return false
	for key: String in ["order","bans","bosses","queue","field","paid"]:
		if not state.get(key) is Array: return false
	if state.wave<0 or state.wave>15 or state.term<1 or state.rev<0 or state.seq<0: return false
	if state.order.size()>Rules.CAPACITY or state.order.size()!=state.pilots.size(): return false
	if me not in state.order or state.host not in state.order: return false
	if not _pilots(state): return false
	if state.report.has("roster") and not _valid_roster(state): return false
	if state.stage=="lobby": return state.wave==0 and state.bans.is_empty()
	if not Rules.Stock.valid_bans(state.bans) or state.bosses.size()!=Rules.WAVE.size(): return false
	for key: Variant in state.bosses:
		if key is not String or key not in Stats.BOSSES: return false
	if state.stage=="strategy": return true
	if state.wave==0: return false
	if state.wave==15 and state.stage not in ["dock","boss","end"]: return false
	if state.stage in ["relay_intro","relay"] and state.pilot not in state.order: return false
	if state.stage in PICKS and not _picks(state): return false
	if state.stage=="boss" or not state.core.is_empty():
		if not _core(state): return false
	return _lanes(state)

static func _pilots(state: Dictionary) -> bool:
	var claimed := []
	var waiting := []
	for id: Variant in state.order:
		if not id is int or id<1 or id>Rules.CAPACITY or state.order.count(id)!=1: return false
		var p: Variant = state.pilots.get(id)
		if not p is Dictionary or not p.get("name") is String or not p.get("ready") is bool or not p.get("status") is String: return false
		if not p.get("fallen",false) is bool: return false
		for key: String in ["life","strategy","frame","ribbons","earned","pay","damage","ack"]:
			if not p.get(key) is int: return false
		if p.frame<0 or p.frame>3 or not Plans.valid_ribbons(p.ribbons): return false
		if p.strategy==0:
			if state.stage not in ["lobby","strategy"] or p.life!=0 or p.frame!=0: return false
			waiting.append(id)
		else:
			if state.stage=="lobby" or p.ribbons or not Plans.valid(p.strategy) or p.strategy in claimed: return false
			if p.life<0 or p.life>Plans.limit(p.strategy): return false
			if state.stage=="strategy" and p.life!=Plans.limit(p.strategy): return false
			claimed.append(p.strategy)
	if state.stage!="strategy": return true
	var turn: Dictionary = state.draft
	if state.wave!=0 or waiting.is_empty() or not turn.get("turns") is Array or not turn.get("passed") is Array: return false
	if turn.turns.size()!=waiting.size() or turn.passed.size()>state.order.size(): return false
	for seat: int in waiting:
		if turn.turns.count(seat)!=1: return false
	for seat: Variant in turn.passed:
		if not seat is int or seat not in state.order or turn.passed.count(seat)!=1: return false
	return true

static func _core(state: Dictionary) -> bool:
	var core: Dictionary = state.core
	if not core.has_all(["key","cap","hp","phase","damage","names"]) or core.key not in Stats.BOSSES: return false
	if core.cap is not int or core.hp is not int or core.damage is not Dictionary: return false
	if state.wave not in Rules.WAVE or state.bosses[Rules.WAVE.find(state.wave)]!=core.key: return false
	if state.crew<1 or state.crew>Rules.CAPACITY: return false
	var basis := Rules.boss_hp(core.key,state.wave,1,state.difficulty)
	if core.cap!=basis*state.crew or not Parts.readable(core,basis): return false
	var final := int(state.wave)==15
	if final and (not core.get("reserve") is Dictionary or core.reserve.size()!=state.crew): return false
	if not final and core.has("reserve"): return false
	if not core.get("plans") is Dictionary or core.plans.size()!=state.crew: return false
	if not core.get("frames") is Dictionary or core.frames.size()!=state.crew: return false
	if not core.names is Dictionary or core.names.size()!=state.crew or core.damage.size()!=state.crew: return false
	if core.hp<0 or core.hp>core.cap or not core.phase is int or core.phase<1 or core.phase>Stats.PHASES[core.key].size()+1: return false
	var total: int = core.hp
	for id: Variant in core.damage:
		if not id is int or id<1 or id>Rules.CAPACITY or not core.names.get(id) is String: return false
		if not core.plans.get(id) is int or not Plans.valid(core.plans[id]): return false
		if not core.frames.get(id) is int or core.frames[id]<0 or core.frames[id]>3: return false
		if state.pilots.has(id) and (core.plans[id]!=state.pilots[id].strategy or core.frames[id]!=state.pilots[id].frame): return false
		if not core.damage[id] is int or core.damage[id]<0 or core.damage[id]>core.cap: return false
		if final:
			var cap := Plans.limit(core.plans[id])
			if not core.reserve.get(id) is int or core.reserve[id]<=0 or core.reserve[id]>cap: return false
		total += core.damage[id]
	if total!=core.cap: return false
	return true

static func _picks(state: Dictionary) -> bool:
	var draft: Dictionary = state.draft
	if not Rules.TIER.has(state.wave) or (state.stage=="bounty" and state.wave>=14): return false
	if draft.get("cards") is not Array or draft.cards.size()!=6: return false
	if draft.get("turns") is not Array or draft.turns.is_empty() or draft.turns.size()>Rules.CAPACITY: return false
	if draft.get("cursor") is not int or draft.cursor<0 or draft.cursor>draft.turns.size(): return false
	var claimed := {}
	var offers := {}
	var modules: bool = state.stage=="module"
	for row: Variant in draft.cards:
		if row is not Dictionary or row.get("taken") is not int: return false
		if modules:
			if row.get("module") is not int or offers.has(row.module): return false
			if not Rules.eligible_reward(row.module,Rules.TIER[state.wave],state.bans): return false
			offers[row.module] = true
		else:
			if not Rules.valid_bounty(row) or offers.has(row.ships): return false
			offers[row.ships] = true
		if row.taken:
			if claimed.has(row.taken): return false
			claimed[row.taken] = row
	if claimed.size()!=draft.cursor: return false
	for id: int in state.order:
		if state.pilots[id].life>0 and id not in draft.turns: return false
	var deliveries: Dictionary = state.gifts if modules else state.contracts
	var pending := 0
	for i: int in draft.turns.size():
		var id: Variant = draft.turns[i]
		if id is not int or id<1 or id>Rules.CAPACITY or draft.turns.count(id)!=1: return false
		if i<draft.cursor:
			if not claimed.has(id): return false
			# A completed turn remains on the board after withdrawal, but
			# only a pilot still on board receives the delivery.
			if not state.pilots.has(id): continue
			if modules:
				if deliveries.get(id)!=claimed[id].module: return false
			elif deliveries.get(id)!=claimed[id]: return false
			pending += 1
		if not state.pilots.has(id) or state.pilots[id].life<=0: return false
	return deliveries.size()==pending

static func _lanes(state: Dictionary) -> bool:
	var boss_index := Rules.WAVE.find(state.wave)
	var sizes: Array = Rules.GROUPS[state.wave]
	for id: int in state.order:
		var lane: Variant = state.lanes.get(id)
		if lane==null and state.pilots[id].life==0: continue
		if lane is not Dictionary or lane.get("seat")!=id or lane.get("difficulty")!=state.difficulty: return false
		if lane.get("cap") is not int or lane.get("basis") is not int: return false
		if lane.get("hull") is not float or lane.hull<=0 or lane.get("hit") is not float or lane.hit<=0: return false
		if lane.get("extra") is not int or lane.extra<0 or lane.extra>2: return false
		if lane.get("bounty") is not int or lane.bounty<0 or lane.bounty>3: return false
		if lane.get("groups") is not Array or lane.groups.size()!=sizes.size()+int(boss_index>=0): return false
		if boss_index>=0 and lane.groups.back()!=state.bosses[boss_index]: return false
		for batch in sizes.size():
			var row: Variant = lane.groups[batch]
			if row is not String or row.length()!=sizes[batch]+(lane.extra if batch==1 else 0): return false
			for key: String in row:
				if key not in Stats.NORMAL and key not in Stats.ELITE: return false
	return true
