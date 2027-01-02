extends "res://tests/fixtures/TestSuite.gd"
const Console := preload("res://tests/presentation/BridgeDriver.gd")
# Real port, flight and debrief controllers. Advance by removing targets, not
# by scripting a play style. No sample here is interpreted as a win rate.
const Lab := preload("res://src/app/Game.gd")
const Run := Lab.Run
const V := Run.Voyage
const S := Lab.Sector
const Build := preload("res://tests/fixtures/BuildFixture.gd")
const P := Run.P
const R := Vector2.RIGHT
const Z := Vector2.ZERO
var lab := Lab.new()

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = k
	lab.flow.handle(e)

func install(r: Run, slot: int, id: int) -> void:
	r.slots[slot] = r.card(id)
	r.pool[id] -= 1

func drafts() -> void:
	var any_badge := false
	var ordinary := false
	# Cover all nine kind/grade pairs at each stop, every credential slot,
	# both mixed contracts and three of each single kind.
	for sample: int in [48,61,98,131,146,153,178,183,221,227]:
		var r := Run.new()
		r.stock_rng.seed = 211+sample*223
		r.set_bans([1,2,5,7,9,11,16])
		for i in 5: install(r,i,[1,19,46,16,43][i])
		r.rebuild()
		check(r.p.active(P.HEAT) and r.p.active(P.COOL),"active examples")
		var hull := 1.0
		var power := 1.0
		var resist := 1.0
		for w: int in [4,8,14]:
			r.wave = w
			var tier: int = {4:3,8:5,14:6}[w]
			var bank := r.p.funds
			var b := r.burden
			check(b.offer(r) and b.choices.size()==3,"three rewards at checkpoint")
			var options := b.choices.duplicate(true)
			check(b.offer(r) and b.choices==options,"reopening cannot reroll")
			var expected := r.sample_cards(3,tier,[P.HEAT,P.COOL,P.AIM])
			var matches := 0
			var names := {}
			var kinds := {}
			var grades := {}
			var j := sample%3
			for i in 3:
				var item := b.choices[i]
				var n: int = item.id
				names[n] = true
				kinds[item.kind] = true
				grades[item.grade] = true
				check(item.wave==w and Run.DATA[n].tier==tier and n not in r.blocked and r.pool[n]>0,"stock and rank")
				check(item.percent==b.SIZE[item.kind][item.grade] and item.percent>0,"each price matches its grade")
				if n==r.TRANSFER:
					any_badge = true
					j = i
					check(w==14 and item.tag in r.transfer_pool() and not r.badge_targets(item.tag).is_empty(),"legal late credential")
					if r.p.active(item.tag): matches += 1
				else:
					if w==14: ordinary = true
					for t: int in r.available_tags(n):
						if r.p.active(t):
							matches += 1
							break
			check(names.size()==3 and kinds.size()==3 and grades.size()==3,"different choices, effects and intensities")
			check(matches>=expected.size()-int(names.has(Run.TRANSFER)),"active affiliations have priority")
			var item := b.choices[j]
			var dest := r.space()
			check(b.accept(r,j) and b.choices.is_empty(),"take one")
			check(r.p.funds==bank and not b.accept(r,j) and not b.offer(r),"free once")
			if item.id==r.TRANSFER:
				check(r.at(dest)==r.TRANSFER and r.slots[dest].badge==item.tag and r.pending.is_empty(),"credential waits in cargo")
				var target: int = r.transfer_targets(dest)[0]
				check(r.transfer(dest,target) and item.tag in r.tags(target),"credential adds chosen affiliation")
			while r.pending.size(): r.choose(0)
			match int(item.kind):
				0: hull *= 1+item.percent*0.01
				1: power *= 1+item.percent*0.01
				2: resist *= 1-item.percent*0.01
			var plan := V.new(w+1,r.fleet_rng,"",b)
			for k: String in ["S","p","R","O"]:
				check(plan.hp(k)==roundi(V.Stats.ROWS[k][V.Stats.HP]*V.HULL_CURVE[w+1]*hull),"independent hull product")
				check(is_equal_approx(plan.damage(k),V.Stats.ROWS[k][V.Stats.DAMAGE]*V.HIT_CURVE[w+1]*power),"independent damage product")
			check(is_equal_approx(plan.received,resist),"independent mitigation product")
		check(r.burden.history.size()==3 and not r.burden.required(15),"no fourth contract")
	check(any_badge and ordinary,"credential optional")
	var blank := Run.new()
	blank.wave = 14
	check(blank.burden.offer(blank),"fallback when all pacts inactive")
	for item in blank.burden.choices:
		check(item.id!=Run.TRANSFER,"no unusable badge offered on empty ship")
	var arena := S.new()
	var proposal := V.new(1,blank.fleet_rng)
	proposal.received = 0.81
	arena.setup(proposal)
	var target := arena.units[0]
	var hp := target.hp
	for i in 100: arena.apply_damage(target,1,true,S.Source.DOT)
	check(hp-target.hp==81 and arena.ledger.dealt==81,"fractional resistance applies once across ticks")
	arena.apply_damage(target,1,true,S.Source.DOT)
	var remainder := target.fraction
	target.exposed = 1
	var prior := target.hp
	arena.apply_damage(target,10,true,S.Source.DOT)
	check(prior-target.hp==10 and is_equal_approx(target.fraction,remainder),"exposure bypasses prism without spending rounding credit")
	target.exposed = 0
	arena.apply_damage(target,1,true,S.Source.DOT)
	check(prior-target.hp==11 and is_equal_approx(target.fraction,0.62),"prism resumes with prior credit")
	arena.apply_damage(target,100000,true,S.Source.SIDE)
	check(target.hp==0 and arena.ledger.dealt==hp,"do not count overkill")

func pressure_rules() -> void:
	var b := V.Ordeals.new()
	check(b.SIZE==[[6,10,14],[5,9,13],[6,10,14]],"three selectable burden scales")
	check("非暴露" in preload("res://src/ui/CampaignText.gd").ordeal({"kind":2,"percent":14}),"prism offer mentions its counter")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1789
	var first := {}
	var recurring := true
	for i in 19000:
		var schedule := V.draw_bosses(rng)
		first[schedule[0]] = first.get(schedule[0],0)+1
		var unique := {}
		for k: String in schedule: unique[k] = true
		if unique.size()!=4: recurring = false
	check(recurring and first.size()==7,"opening weights preserve seven contenders and no repeats")
	for key: String in V.Stats.BOSSES:
		check(abs(first[key]-(2000 if key in ["D","O"] else 3000))<240,"opening pool weight "+key)
	var v := V.new(4,rng,"K",b)
	v.received = 0.86
	v.groups = PackedStringArray(["K"])
	var sector := S.new()
	sector.setup(v)
	var core := sector.boss.core
	sector.intro = 0
	sector.boss.time = 1
	core.guard = 0
	var start := core.hp
	sector.apply_damage(core,100,false,S.Source.MAIN)
	check(start-core.hp==86,"prism applies to a protected boss")
	core.exposed = 60
	sector.hit_unit(core,core.p,R,false,100,S.Source.MAIN)
	check(start-core.hp==228,"exposed boss gets full 142 percent, no prism")
	core.exposed = 0
	sector.apply_damage(core,100,false,S.Source.DOT)
	check(start-core.hp==314,"boss prism returns after exposure")

func award_ui() -> void:
	var f := lab.flow
	var dock := f.dock
	for scenario in 4:
		f.title()
		var r := Run.new()
		lab.campaign = r
		r.tier = 5
		r.wave = 3
		f.rest()
		if scenario in [0,3]:
			for i in range(8,18): install(r,i,[1,2,3,5,6,7,8,10,11,14][i-8])
		if scenario==2:
			dock.arrival.finish()
			var hover := InputEventMouseMotion.new()
			hover.position = dock.offset+Vector2(1600,884)
			f.handle(hover)
		Console.passage(lab)
		dock.execute("launch")
		Console.passage(lab)
		lab.sector.finished = true
		lab._process(lab.feedback.finish_delay+.01)
		check(dock.drafting and dock.arrival.visible,"arrival precedes the mandatory draft")
		dock.arrival.finish()
		if scenario==2:
			check(dock.active_station()==0,"the previous launch position cannot select the third reward")
			var release := InputEventMouseButton.new()
			release.position = dock.offset+Vector2(1245,783)
			release.button_index = MOUSE_BUTTON_LEFT
			f.handle(release)
			check(dock.active_station()==0,"a release from the combat report cannot select a reward")
		var item := r.burden.choices[0]
		var j: int = item.id
		var locked := r.offers.duplicate()
		var frozen := r.frozen
		key(KEY_R)
		key(KEY_F)
		dock.execute("launch")
		check(dock.drafting and locked==r.offers and r.frozen==frozen and r.wave==4,"no market while selecting")
		dock.execute("reward 0")
		check(dock.dialog.kind==dock.Kind.MODULE and dock.dialog.module_id==j,"reward inspection")
		key(KEY_ESCAPE)
		if scenario in [0,3]:
			var old := r.slots.duplicate(true)
			dock.execute("claim 0")
			check(r.waiting.size()==1 and r.waiting[0].id==j and r.slots==old and not dock.modal_open(),"full hold never overwrites another card")
			if scenario==0:
				r.exchange(9,0)
				check(r.at(9)==j and r.at(0)==old[9].id and r.waiting.is_empty(),"making space auto-claims a prize")
			else:
				var reserved: int = r.pool[j]
				dock.execute("launch")
				check(r.waiting.is_empty() and r.slots==old and r.pool[j]==reserved+1,"launch forfeits an unclaimed prize and returns reserved stock")
		elif scenario==1:
			install(r,8,j)
			install(r,9,j)
			r.rebuild()
			dock.execute("claim 0")
			check(r.wave==4 and r.pending.size() and dock.drafting and r.slots[8].elite,"award can trigger triple discovery")
			while r.pending.size(): dock.execute("choice 0")
		else:
			var expected: int = r.burden.choices[1].id
			key(KEY_RIGHT)
			key(KEY_ENTER)
			check(r.burden.history[0].id==expected,"right then enter claims the second reward")
		check(r.wave==5 and r.burden.history.size()==1 and not dock.drafting,"only one port advance")
	f.title()

func victory_snapshot() -> void:
	const Checkpoint := preload("res://src/persistence/Checkpoint.gd")
	for plan: int in [Run.Strategy.GRADUATE,Run.Strategy.VETERANS]:
		var r := Run.new()
		r.set_bans([1,2,5,7,9,11,16])
		r.choose_strategy(plan)
		install(r,0,1)
		r.wave = 12
		for wave in range(13,16):
			r.enter()
			if wave==(13 if plan==Run.Strategy.GRADUATE else 15):
				check(r.use_strategy([0]),"assign the crew before the last battle")
			r.leave()
		lab.campaign = r
		lab.flow.launch(r.voyage)
		lab.duel.finished = true
		lab.duel.armor = 37
		var saved := Checkpoint.capture(r,"won")
		var restored := Checkpoint.restore(saved)
		check(restored and restored.slots==r.slots and restored.tactics==r.tactics,"same crew in the victory snapshot")
		check(restored.quality(1)==r.quality(1) and restored.events==r.events,"crew quality and events persist")
		check(lab.flow.voyage_complete() and not lab.flow.bound_for_port(),"the fifteenth battle ends the voyage")
		lab.flow.title()

func all_ports() -> void:
	var f := lab.flow
	f.title()
	f.begin_voyage()
	var r := lab.campaign
	check(r.ledger.audit==null,"normal desktop launch is opt-in")
	var audit := S.Journal.Audit.new()
	r.ledger.audit = audit
	r.stock_rng.seed = 562840
	r.fleet_rng.seed = 71993
	key(KEY_ENTER)
	check(f.bans.selecting,"strategy selection follows the rolled pool")
	key(KEY_ENTER)
	var seen := []
	var contracts := 0
	for wave in range(1,16):
		check(f.dock.visible and not f.dock.drafting and r.wave==wave,"one rest per wave %d"%wave)
		f.dock.arrival.finish()
		var plan := r.voyage
		var stock := r.offers.duplicate()
		check(plan.id==wave and r.burden.history.size()==contracts,"correct contract count %d"%wave)
		check(plan.bonus_hull==r.burden.hull and plan.bonus_damage==r.burden.power and plan.received==r.burden.received,"burden applied on entry %d"%wave)
		if wave in V.BOSS:
			check(plan.boss_key not in seen and plan.enhanced==(wave==15),"unrepeated boss")
			seen.append(plan.boss_key)
		f.dock.execute("launch")
		Console.passage(lab)
		var d := lab.sector
		check(d.voyage==plan and d.ledger==r.ledger,"battle owns correct plan and log")
		check(d.audit==audit and audit.row.wave==wave and audit.row.ticks==0 and not audit.persist,"fresh in-memory flight record")
		lab.waiting = false
		if wave==15:
			d.intro = 0
			d.protected_ticks = 0
			d.hurt(5000,S.Kind.FIELD,R)
			lab.advance(Z,R,false,Z)
			check(d.finished and r.ledger.taken>0 and r.last_loss==10,"final defeat costs ten defense")
			check(audit.last.outcome=="lost" and audit.last.enemy_armor>0 and audit.row.is_empty(),"lost attempt logged exactly once")
			lab.feedback.finish_delay = 0
			var reserve := r.defense
			lab._process(.01)
			check(f.dock.visible and r.voyage==plan and stock==r.offers and not f.dock.drafting,"same plan and stock after return")
			Console.passage(lab)
			f.dock.execute("launch")
			Console.passage(lab)
			d = lab.sector
			lab.waiting = false
			check(not d.finished and d.voyage==plan and r.defense==reserve and r.burden.history.size()==contracts,"regroup keeps burden and depleted defense")
		for batch in d.waves.size():
			d.intro = 0
			d.protected_ticks = 99
			lab.advance(Z,R,false,Z)
			check(not d.finished and d.wave==batch,"phase entered %d/%d"%[wave,batch])
			preload("res://tests/fixtures/BuildFixture.gd").clear_stream(d)
			for u in d.units:
				if not d._main(u): continue
				if u.k in d.BOSSES: check(u.cap==plan.hp(u.k) and u.k==plan.boss_key,"same actual draw")
				d.kill(u)
			lab.advance(Z,R,false,Z)
			check(d.finished==(batch+1==d.waves.size()),"all hulls required")
		lab.feedback.finish_delay = 0
		check(r.ledger.bosses==seen.size(),"boss ledger %d"%wave)
		check(audit.last.outcome=="cleared" and audit.last.boss==plan.boss_key and audit.last.ticks==2*d.waves.size(),"separate wave log without downtime")
		check(audit.last.boss_ticks==(1 if plan.boss_key else 0),"only live boss ticks")
		f._choose(0)
		if wave in [4,8,14]:
			check(r.wave==wave and f.dock.drafting and r.burden.choices.size()==3,"claim before next shop")
			var index := 0
			if r.burden.choices[index].id==Run.TRANSFER: index = 1
			var n: int = r.burden.choices[index].id
			f.dock.execute("claim %d"%index)
			while r.pending.size(): f.dock.execute("choice 0")
			contracts += 1
			check(r.normals(n).size()==1 and r.burden.history.size()==contracts and not r.burden.required(wave),"permanent award exactly once")
	check(lab.menu and not f.dock.visible and contracts==3 and seen==r.schedule and r.ledger.bosses==4,"four bosses then return to the bridge")
	check(r.ledger.taken>0 and r.rescues==0,"regroup retains battle statistics")
	check(audit.serial==16 and audit.row.is_empty(),"fifteen sorties plus one breach")
	Console.solo(lab)
	Console.settle(lab)
	if f.session.prompt=="lesson": Console.choose(lab,"second")
	check(f.session.prompt=="difficulty","a new run after victory offers a difficulty choice")
	key(KEY_ENTER)
	check(f.bans.visible and r!=lab.campaign and not lab.campaign.ledger.bosses and not lab.campaign.burden.history.size(),"new flight resets both ledgers")
	key(KEY_ESCAPE)

func _ready() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.set_physics_process(false)
	lab.set_process(false)
	lab.fixed_view = true
	Console.wake(lab)
	key(KEY_U)
	Console.settle(lab)
	check(lab.flow.bridge.panel.page=="home" and lab.preferences.allowed(0,KEY_U),"old service key is available for rebinding")
	pressure_rules()
	drafts()
	award_ui()
	all_ports()
	victory_snapshot()
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()
