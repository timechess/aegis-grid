extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# A draft is part of a completed boss battle. Cards are not held in the
# warehouse until committed. During a draft no other stock actions are legal.
const TIER := {4:3,8:5,14:6}
const KINDS := [Msg.ordeals_reforge,Msg.ordeals_frenzy,Msg.ordeals_plating]
const SIZE := [[6,10,14],[5,9,13],[6,10,14]]

var choices: Array[Dictionary] = []
var history: Array[Dictionary] = []
var hull := 1.0
var power := 1.0
var received := 1.0
var next_funds := 0

func collect_funds() -> int:
	var value := next_funds
	next_funds = 0
	return value

func required(w: int) -> bool:
	if w not in TIER: return false
	for entry in history:
		if entry.wave==w: return false
	return true

static func pick(items: Array, rng: RandomNumberGenerator) -> Variant:
	return items.pop_at(rng.randi_range(0,items.size()-1))

func offer(run: Variant) -> bool:
	if not required(run.wave) or not run.pending.is_empty(): return false
	if not choices.is_empty(): return true
	var rank: int = TIER[run.wave]
	var active := []
	for t: int in run.p.NAMES.size():
		if run.p.active(t): active.append(t)
	var candidates: Array = run.sample_cards(3,rank,active) if not active.is_empty() else []
	if candidates.size()<3:
		candidates.append_array(run.sample_cards(3-candidates.size(),rank,[],candidates))
	var badge := -1
	var rng: RandomNumberGenerator = run.stock_rng
	if rank==6 and run.pool[run.TRANSFER]>0 and rng.randf()<0.32:
		var usable: Array = run.transfer_pool().filter(func(t: int) -> bool: return not run.badge_targets(t).is_empty())
		var preferred: Array = run.common(usable,active)
		if not usable.is_empty():
			badge = pick(preferred if preferred.size() else usable,rng)
			if candidates.size()==3: candidates.pop_back()
			candidates.append(run.TRANSFER)
	if candidates.size()!=3: return false
	var kinds := [0,1,2]
	var grades := [0,1,2]
	for j in 3:
		var n: int = pick(candidates,rng)
		var kind: int = pick(kinds,rng)
		var grade: int = pick(grades,rng)
		choices.append({"id":n,"wave":run.wave,"kind":kind,"grade":grade,"percent":SIZE[kind][grade],
			"tag":badge if n==run.TRANSFER else -1,"funds":grade+1})
	return true

func accept(run: Variant, j: int) -> bool:
	if j<0 or j>=choices.size() or not run.pending.is_empty(): return false
	var choice: Dictionary = choices[j]
	var n: int = choice.id
	if choice.wave!=run.wave or not required(choice.wave) or run.pool[n]<=0: return false
	var scale: float = choice.percent/100.0
	match int(choice.kind):
		0: hull *= 1+scale
		1: power *= 1+scale
		2: received *= 1-scale
	var entry := choice.duplicate()
	entry.funds = int(choice.grade)+1
	next_funds = entry.funds
	# Unlock the port before acquisition so an immediate pickup and a
	# queued pickup trigger the same receive and merge rules.
	history.append(entry)
	choices.clear()
	run.reward(n,true,choice.tag)
	return true
