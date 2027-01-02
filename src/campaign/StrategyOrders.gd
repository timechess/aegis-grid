extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# The UI asks for legal pairs of slot or faction indices. Executing a choice
# rechecks the same list without ever advancing the random stream on hover.
const S := preload("res://src/build/Strategies.gd")
const P := preload("res://src/build/Pacts.gd")
const D := preload("res://src/build/Modules.gd").DATA
const COMBAT := P.COMBAT
const MINOR := P.MINORS
const DOUBLE := [S.TRADE,S.REMOTE]
const INSTANT := [S.RETEST,S.REQUISITION,S.TRADE,S.PRISM,S.VETERANS,S.GRADUATE]
const LESSONS := 3
var _host: WeakRef
var r: Variant:
	get: return _host.get_ref()

func _init(run: Variant) -> void:
	_host = weakref(run)

func preview(id: int = -1) -> Dictionary:
	if id<0: id = r.strategy
	if not S.valid(id): return {}
	return S.CARDS[id]

func faction(id: int) -> int:
	return S.faction(id)

func blocked(id: int) -> bool:
	return S.faction(id) in r.bans

func can_clear() -> bool:
	return not r.locked_port() and r.strategy!=S.GRADUATE and not assignment().is_empty()

func verb() -> String:
	var cost: int = preview().cost
	return (Msg.strategy_orders_spend_two if cost==2 else Msg.strategy_orders_spend_credit) if cost else (Msg.strategy_orders_confirm_copy if r.strategy==S.COPY else Msg.strategy_orders_set_target)

func battle_hook() -> StringName:
	var id: int = r.strategy
	return S.CARDS[id].hook if S.valid(id) and battle(id) else &""

func status(choices: Array) -> String:
	var id: int = r.strategy
	if r.tactics.get("flipped",false): return Msg.strategy_orders_in_combat if battle(id) else Msg.strategy_orders_need_six
	if blocked(id): return Msg.strategy_orders_restricted
	if not S.CARDS[id].active: return Msg.strategy_orders_passive
	if r.locked_port(): return Msg.strategy_orders_prep_ended
	if r.events.get("done",false): return Msg.strategy_orders_used_here
	if assignment() in choices: return Msg.strategy_orders_selected
	if choices.size(): return Msg.strategy_orders_activate if id in INSTANT else Msg.strategy_orders_set_target_2
	if id==S.GRADUATE and r.tactics.get("graduate",false): return Msg.strategy_orders_graduated
	if id==S.PRISM and r.wave%2==1: return Msg.strategy_orders_not_yet
	if r.p.funds<S.CARDS[id].cost: return Msg.dock_run_not_enough_credits
	return Msg.strategy_orders_no_target if available() else Msg.strategy_orders_not_yet

func idle(rows: Array) -> String:
	if r.tactics.get("flipped",false): return S.CARDS[r.strategy].note
	if not S.CARDS[r.strategy].active: return Msg.strategy_orders_passive_strategies_trigger_automatically_when_ready
	if r.locked_port(): return Msg.strategy_orders_no_target_changes_during_final_preparations
	if r.events.get("done",false): return Msg.strategy_orders_already_activated_at_this_dock
	if not available(): return status(rows)
	match r.strategy:
		S.TRAIN: return Msg.strategy_orders_no_fitted_modules_can_gain_a
		S.RELAUNCH: return Msg.strategy_orders_fit_a_module_that_grants_stacks
		S.RETEST: return Msg.strategy_orders_no_owned_module_grants_stacks_on
		S.REMOTE: return Msg.strategy_orders_equip_one_module_in_each_of
		S.REQUISITION: return Msg.strategy_orders_needs_a_free_cargo_slot_and
		S.PRISM: return Msg.strategy_orders_needs_a_standard_module_and_a
	return Msg.strategy_orders_no_valid_target

func forecast(pick: Array) -> Dictionary:
	var i: int = pick[0]
	var n: int = r.at(i)
	match r.strategy:
		S.REQUISITION: return {"line":Msg.strategy_orders_receive_a_random_eligible_combat_module}
		S.PRISM: return {"models":prism_candidates(i)}
		S.TRADE: return {"line":Msg.strategy_orders_the_traded_module_goes_on_the}
		S.GRADUATE: return graduation()
		S.VETERANS: return {"model":n,"blocked":promotion_block(i)}
	var q: Variant = r.get_script().new()
	r.copy_port_to(q)
	if not q.use_strategy(pick): return {"line":""}
	match r.strategy:
		S.TRAIN: return {"limit":q.trigger_limit(n)}
		S.REMOTE:
			var tags := []
			for index: int in pick:
				var model: int = q.at(index)
				if D[model].get("target",0) not in [r.PARTNER_ACTIVE,r.PAIR_ACTIVE,r.PARTNER_MINOR] and model not in [37,70]: continue
				for tag: int in q.stack_targets(model):
					if tag not in tags: tags.append(tag)
			return {"tags":tags} if tags.size() else {"line":Msg.strategy_orders_both_keep_their_original_partners}
		S.RELAUNCH:
			var base: Variant = r.get_script().new()
			r.copy_port_to(base)
			base.actions.reset_assignment()
			base.settle()
			q.settle()
			return {"extra":int(q.gains.get(n,0))-int(base.gains.get(n,0))}
		S.FOCUS: q.actions.prepare()
	var gains := {}
	for t in P.NAMES.size():
		var gain: int = q.p.layers[t]-r.p.layers[t]
		if gain>0: gains[t] = gain
	return {"gains":gains}

func active_tags(i: int, allowed := COMBAT) -> Array:
	var result := []
	if i<0 or not r.owns_slot(i): return result
	for t: int in r.tags(i):
		if t in allowed and r.p.active(t) and not r.excluded_major(t): result.append(t)
	return result

func reset_assignment() -> void:
	r.events.erase("choice")
	r.events.erase("models")

func assignment() -> Array:
	var a: Array = r.events.get("choice",[])
	if a.is_empty(): return []
	var ids: Array = r.events.get("models",[])
	if ids.size()!=a.size(): return []
	for j in a.size():
		if r.at(a[j])!=ids[j]: return []
	return a

func remote(n: int, local: int) -> int:
	if r.strategy!=S.REMOTE: return local
	var a := assignment()
	if a.size()==2 and r.owns_slot(a[0]) and r.owns_slot(a[1]):
		if r.at(a[0])==n: return a[1]
		if r.at(a[1])==n: return a[0]
	return local

func available() -> bool:
	var id: int = r.strategy
	if not S.valid(id) or not S.CARDS[id].active or r.locked_port() or r.wave<1: return false
	if r.tactics.get("flipped",false) or r.events.get("done",false) or r.pending.size(): return false
	match id:
		S.RELAUNCH: return r.wave>=3 and r.wave%2==1
		S.RETEST,S.PRISM: return r.wave%2==0 and r.p.funds>=S.CARDS[id].cost
		S.REQUISITION: return r.wave%3==0 and r.p.funds>=S.CARDS[id].cost and r.space()>=8
		S.GRADUATE: return not r.tactics.get("graduate",false) and not r.slots.any(func(item: Dictionary) -> bool: return item.get("pupil",false))
		S.VETERANS: return r.p.funds>=S.CARDS[id].cost
	return true

func requisition() -> Array:
	var all := []
	var active := []
	for n: int in r.eligible_cards():
		if D[n].kind!=Msg.modules_combat: continue
		all.append(n)
		for t: int in D[n].tags:
			if r.p.active(t):
				active.append(n)
				break
	return active if active.size() else all

func prism_candidates(i: int) -> Array:
	var n: int = r.at(i)
	if not n or r.slots[i].elite or D[n].get("stored",false): return []
	return r.eligible_cards(D[n].tier,[P.FOLD],[n])

func fits(a: int) -> bool:
	return a>=0 and a<8 and r.owns_slot(a) and r.owns_slot(a^1) and D[r.at(a)].tier==D[r.at(a^1)].tier

func stayed(i: int) -> bool:
	return r.at(i)>0 and r.slots[i].get("sortie",-2)==r.wave-1 and r.slots[i].get("position",-1)==i

# The medal is installed after the last departure quote and removed
# before the next arrival. Conditional combat effects remain selectable.
func promotion_block(i: int) -> String:
	var n: int = r.at(i)
	if not n or i>=8 or r.slots[i].elite: return Msg.dock_strategy_select_a_standard_module
	if not r.owns_slot(i): return Msg.medal_duplicate
	if not r.effect_enabled(n): return Msg.medal_socket
	var card: Dictionary = D[n]
	var timing: String = card.get("when",card.get("relay",""))
	if timing=="launch": return Msg.medal_launch
	if timing=="obtain": return Msg.medal_obtain if card.has("when") else Msg.medal_arrive
	if timing=="arrive": return Msg.medal_arrive
	if card.kind==Msg.modules_combat or timing=="limit": return ""
	if card.has("target") and not card.has("when"):
		if card.get("hybrid",false) and not r.triggers_left(n): return Msg.medal_spent
		return ""
	return Msg.medal_port

func graduation() -> Dictionary:
	var left := maxi(0,LESSONS-int(r.tactics.get("lessons",0)))
	return {"remaining":left,"wave":r.wave+left}

func options() -> Array:
	var out := []
	if not available(): return out
	var id: int = r.strategy
	if id==S.REQUISITION: return [[0]] if requisition().size() else []
	if id==S.TRADE:
		for i in 18:
			if not r.at(i): continue
			for j: int in r.offers.size():
				var incoming: int = r.offers[j]
				if not incoming or D[incoming].get("instant",false): continue
				if D[incoming].get("stored",false) and i<8 and r.space()<8: continue
				out.append([i,j])
		return out
	for i in (18 if S.CARDS[id].targets==&"owned" else 8):
		var n: int = r.at(i)
		if not n: continue
		var d: Dictionary = D[n]
		if d.get("stored",false): continue
		if id not in [S.GRADUATE,S.PRISM,S.VETERANS,S.RETEST] and not r.owns_slot(i): continue
		match id:
			S.TRAIN:
				if n==117 and r.at(r.local_partner(n))==125 and r.quality(125)==2: continue
				if d.has("target") and not d.has("when") and not d.get("hybrid",false) and r.effect_enabled(n): out.append([i])
			S.RELAUNCH:
				if r.launch_growth(n): out.append([i])
			S.RETEST:
				if d.get("when","")=="obtain": out.append([i])
			S.VETERANS:
				if promotion_block(i).is_empty(): out.append([i])
			S.GRADUATE:
				if not r.slots[i].elite: out.append([i])
			S.FOCUS:
				if active_tags(i).size(): out.append([i])
			S.REMOTE:
				for j in 8:
					if i/2!=j/2 and r.owns_slot(j): out.append([i,j])
			S.PRISM:
				if prism_candidates(i).size(): out.append([i])
	return out

func use(a: Array) -> bool:
	if a not in options(): return false
	var i: int = a[0]
	var n: int = r.at(i)
	match r.strategy:
		S.RETEST:
			if not r.pay(S.CARDS[r.strategy].cost): return false
			r._obtain(n,r.slots[i].elite,1,true)
		S.REQUISITION:
			var pick: Array = r.Stock.draw(requisition(),r.pool,r.stock_rng,1)
			if pick.is_empty() or not r.pay(S.CARDS[r.strategy].cost): return false
			r.reward(pick[0])
		S.TRADE:
			var j: int = a[1]
			var incoming: int = r.offers[j]
			var badge: int = r.badges.get(j,-1)
			var traded: Dictionary = r.tactics.get_or_add("traded",{})
			var original: Dictionary = traded.get(j,{})
			var item: Dictionary = r.slots[i]
			r.unbind(i)
			r.slots[i] = {}
			traded[j] = item
			r.offers[j] = n
			r.badges.erase(j)
			if item.has("badge"): r.badges[j] = item.badge
			r.discounts.erase(j)
			r.receipts.erase(j)
			r.rebuild()
			r.acquire(incoming,0,i,true,badge,original)
			r._check_frequency()
		S.VETERANS:
			if not r.pay(S.CARDS[r.strategy].cost): return false
			r.slots[i].medal = true
		S.PRISM:
			var pick: Array = r.Stock.draw(prism_candidates(i),r.pool,r.stock_rng,1)
			if pick.is_empty() or not r.pay(S.CARDS[r.strategy].cost): return false
			r.pool[n] += r.stock_count(i)
			r.unbind(i)
			r.slots[i] = {}
			r.pool[pick[0]] -= 1
			r.rebuild()
			r.acquire(pick[0],0,i)
		S.GRADUATE:
			for item: Dictionary in r.slots: item.erase("pupil")
			r.slots[i].pupil = true
			r.tactics.lessons = 0
			r.tactics.erase("lesson_wave")
		_:
			r.events.choice = a.duplicate()
			r.events.models = a.map(func(k: int) -> int: return r.at(k))
			r.note = Msg.strategy_orders_strategy_target_set
			return true
	r.events.done = true
	r.note = Msg.strategy_orders_strategy_activated
	return true

func eligible() -> Array:
	var a := assignment()
	return a if not a.is_empty() and a in options() else []

func prepare() -> void:
	if r.strategy not in [S.FOCUS,S.RELAUNCH,S.TRAIN,S.REMOTE]: return
	var a := eligible()
	if a.is_empty():
		reset_assignment()
		return
	r.events.action = a.duplicate()
	if r.strategy==S.FOCUS: r.strategy_layers(active_tags(a[0]),5)

func after_settle() -> void:
	for i in 8:
		if r.slots[i].get("medal",false): r.events.temporary = [i]
	r.rebuild()
	if r.strategy>=S.FURNACE and r.p.advanced(S.faction(r.strategy)):
		r.tactics.flipped = true

func return_crew() -> void:
	r.events.erase("temporary")
	for item: Dictionary in r.slots: item.erase("medal")

func battle(id: int) -> bool:
	if id!=r.strategy: return false
	if id<S.FURNACE: return true
	return r.tactics.get("flipped",false) and r.p.advanced(S.faction(id))

func before_flip(id: int) -> bool:
	return r.strategy==id and not r.tactics.get("flipped",false)

func update_stats() -> void:
	var bonus := 0.0
	var hull := 0.0
	match r.strategy:
		S.CROSS:
			for i in range(0,8,2):
				var left := active_tags(i,range(6))
				var right := active_tags(i+1,range(6))
				if left.size() and right.size() and (left[0]!=right[0] or left.size()>1 or right.size()>1):
					bonus += 0.25
					hull += 0.12
		S.FIREPOWER:
			var count := 0
			for t: int in COMBAT:
				if r.p.active(t): count += 1
			bonus = 0.16*floori(count/2.0)
		S.BARRIER:
			for i in 8:
				if r.slots[i].get("elite",false) and D[r.at(i)].tier<=3: bonus += 0.09
			hull = bonus
	if bonus!=r.p.cannon_bonus or hull!=r.p.hull_bonus:
		r.p.cannon_bonus = bonus
		r.p.hull_bonus = hull
		r.p.compile_stats()

func graduate() -> void:
	if r.strategy!=S.GRADUATE or r.wave<=0 or r.tactics.get("lesson_wave",-1)==r.wave: return
	for i in 8:
		var item: Dictionary = r.slots[i]
		if not item.get("pupil",false) or item.elite or item.get("sortie",-1)!=r.wave: continue
		r.tactics.lesson_wave = r.wave
		r.tactics.lessons = int(r.tactics.get("lessons",0))+1
		if r.tactics.lessons>=LESSONS:
			item.stock = int(item.get("stock",1))
			item.elite = true
			item.erase("pupil")
			r.tactics.graduate = true
			r.rebuild()

func discount(n: int) -> int:
	if not n or D[n].get("instant",false): return 0
	if before_flip(S.FURNACE) and P.HEAT in D[n].tags and not r.events.get("furnace",false): return 1
	return 0

func sell_old() -> void:
	if before_flip(S.SALVAGE) and not r.events.get("salvage",false):
		r.events.salvage = true
		r.events.salvage_roll = true
		r.p.free += 1

func stock(j: int,tag: int,rank := 0,exclude := 0,price_cut := 0) -> bool:
	if j<0:
		j = r.offers.find(0)
		if j<0:
			for k in range(r.offers.size()-1,-1,-1):
				if k not in r.receipts:
					j = k
					break
	if j<0: return false
	var current: Array = r.offers.duplicate()
	current.append(exclude)
	var sample: Array = r.sample_cards(1,rank,[tag] if tag>=0 else [],current)
	if sample.is_empty(): return false
	r.replace_offer(j,sample[0])
	if price_cut: r.discounts[j] = price_cut
	return true
