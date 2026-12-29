extends RefCounted

# A pilot owns the private port. On sealing it they announce the small,
# immutable set of active minor protocols. Picks never carry stat values.
const P := preload("res://src/build/Pacts.gd")
const TURN_MS := 15000
const PASS := -1
const PRIORITY := [P.REPAIR,P.WAVE,P.VOLLEY,P.AIM,P.COOL,P.ASH,P.FUEL,P.SHARE,P.LUCK,P.PAY]

static func offer(build: P) -> Dictionary:
	var result := {}
	for tag: int in P.MINORS:
		if build.active(tag): result[tag] = [build.count_for(tag),build.layers[tag]]
	return result

static func valid(bank: Variant) -> bool:
	if bank is not Dictionary or bank.size()>P.MINORS.size(): return false
	for t: Variant in bank:
		if t is not int or t not in P.MINORS: return false
		var item: Variant = bank[t]
		if item is not Array or item.size()!=2 or item[0] is not int or item[1] is not int: return false
		if item[0]<P.FIRST[t] or item[0]>8 or item[1]<0 or item[1]>P.LAYER_CAP: return false
	return true

# Maxima are independent. A 3-piece 99 and a 2-piece 125 give 3 pieces
# at 125 stacks, regardless of turn order. Neither input is mutated.
static func merge(current: Array, contribution: Array) -> Array:
	return [maxi(current[0],contribution[0]),maxi(current[1],contribution[1])]

static func combined(draft: Dictionary) -> Dictionary:
	var best := {}
	for id: int in draft.picks:
		var tag: int = draft.picks[id]
		if tag!=PASS:
			best[tag] = merge(best.get(tag,[0,0]),draft.offers[id][tag])
	return best

static func available(bank: Dictionary,best: Dictionary,tag: int) -> bool:
	if not bank.has(tag): return false
	return not best.has(tag) or bank[tag][0]>best[tag][0] or bank[tag][1]>best[tag][1]

# If a player runs out of time prefer improving a combat effect to an
# economy effect. The captain resolves all ties in a fixed order.
static func automatic(bank: Dictionary,best: Dictionary) -> int:
	var choice := PASS
	var high := -1
	for tag: int in PRIORITY:
		if not available(bank,best,tag): continue
		var current: Array = best.get(tag,[0,0])
		var item: Array = bank[tag]
		var score := maxi(0,item[1]-int(current[1]))
		if current[0]==0: score += 20
		if P.SECOND[tag] and item[0]>=P.SECOND[tag] and current[0]<P.SECOND[tag]: score += 30
		if tag in P.COMBAT: score += 2000
		elif tag==P.SHARE: score += 1000
		if score>high:
			high = score
			choice = tag
	return choice

static func readable(state: Dictionary) -> bool:
	var draft: Dictionary = state.draft
	if draft.get("turns") is not Array or draft.get("offers") is not Dictionary or draft.get("picks") is not Dictionary: return false
	var order: Array = draft.turns
	if draft.get("cursor") is not int or draft.cursor<0 or draft.cursor>order.size(): return false
	if order.size()<2 or order.size()>state.order.size() or draft.picks.size()!=draft.cursor: return false
	if draft.offers.size()>order.size() or not state.core.is_empty(): return false
	for id: int in state.order:
		if order.count(id)!=int(state.pilots[id].life>0): return false
	for id: Variant in draft.offers:
		if id is not int or id not in order or not valid(draft.offers[id]): return false
	var best := {}
	for i in order.size():
		var id: Variant = order[i]
		if id is not int or id not in state.order: return false
		if i>=draft.cursor: continue
		var tag: Variant = draft.picks.get(id)
		if tag is not int: return false
		if tag==PASS: continue
		var bank: Dictionary = draft.offers.get(id,{})
		if not available(bank,best,tag): return false
		best[tag] = merge(best.get(tag,[0,0]),bank[tag])
	return true
