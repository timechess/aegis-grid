extends "res://tests/fixtures/TestSuite.gd"
const Run := preload("res://src/campaign/DockRun.gd")
const Save := preload("res://src/persistence/Checkpoint.gd")
const S := Run.Strategy
const P := Run.P
const Forecast := preload("res://src/ui/DockForecast.gd")

func sample(ids: Array,strategy := 0,wave := 3) -> Run:
	var r := Run.new()
	if strategy: check(r.choose_strategy(strategy),"can choose once")
	r.stock_rng.seed = 127
	r.p.rng.seed = 941 # Keep Windfall rolls reproducible as well as stock.
	r.fleet_rng.seed = 463
	r.wave = wave
	r.tier = 6
	r.p.funds = 40
	r.offers.resize(6)
	for i in ids.size():
		var n: int = ids[i]
		if n:
			r.slots[i] = r.card(n)
			r.pool[n] -= 1
	r.rebuild()
	return r

func obtain() -> void:
	var r := sample([34,77])
	for j in 6:
		r.replace_offer(1,10)
		r.buy(1)
		r.sell(8)
		check(r.p.layers[P.ETCH]==9*(j+1) and r.p.layers[P.ASH]==3*(j+1)
				and r.p.layers[P.REPAIR]==2*(j+1),"new model after selling the only copy %d"%j)
	check(r.uses.get(34)==6 and r.uses.get(77)==6 and r.uses.get(10)==6,"no model or port cap")
	# Reproduce the 46 same-port trades that earned 184 layers with an elite 34.
	r = sample([34,166,14,50])
	r.slots[0] = r.card(34,true)
	r.pool[34] -= 2
	r.p.layers[P.PAY] = 150
	r.rebuild()
	var funds := r.p.funds
	for j in 46:
		r.replace_offer(1,5)
		check(r.price(1)==1 and r.buy(1) and r.sell(8)!=null and r.p.funds==funds,
				"Dividend can fund another sale and repurchase %d"%j)
	check(r.uses.get(34)==46 and r.p.layers[P.REPAIR]==184 and r.p.layers[P.ETCH]==184,
			"each reacquisition after selling the last copy is worth the full elite reward")
	r = sample([34])
	for j in 3: r.reward(10)
	check(r.at(8)==10 and r.slots[8].elite and r.uses[34]==1 and r.p.layers[P.ETCH]==14
			and r.p.layers[P.ASH]==12 and r.p.layers[P.REPAIR]==2,"third copy resolves once at elite rank")
	if r.pending.size():
		r.choose(0)
		check(r.uses[34]==2,"discovery is a separate acquisition")
	r = sample([34,122,123,10],S.RETEST,2)
	check(r.use_strategy([3]) and not r.use_strategy([3]),"retest once in even port")
	check(r.p.layers[P.ETCH]==3 and not r.uses.has(34) and r.p.funds==39,"retest never creates a purchase")
	r.leave()
	r.enter()
	check(r.p.layers[P.ETCH]==6 and not r.uses.has(34),"echo on arrival is not acquisition")
	r = sample([10,16],S.COPY,4)
	r.enter()
	check(r.at(8)==28 and r.recast(8,0) and r.p.layers[P.ETCH]==3 and r.at(8)==10,"copied module enters inventory")
	r.reward(16)
	check(r.p.layers[P.ETCH]==11,"tier scales pickup")
	r = sample([34],0,4)
	check(r.burden.offer(r),"offer a fourth-wave reward")
	var choice := 1 if r.burden.choices[0].id==34 else 0
	check(r.burden.accept(r,choice) and not r.burden.accept(r,choice),"commit one reward before opening the hold")
	check(r.uses.get(34)==1 and r.p.layers[P.ETCH]==2 and r.p.layers[P.REPAIR]==2,"receiving a new model from a boss counts once")

func survival_growth() -> void:
	# The native pairs work even when those stand-alone minor cards are banned.
	var r := Run.new()
	r.set_bans([P.RAM,P.TIME,P.FOLD,P.REPAIR,P.WAVE,P.COOL,P.SHARE])
	for i in 6:
		var n: int = [19,128,34,166,39,129][i]
		check(n not in r.blocked,"an open major retains its printed minor "+str(n))
		r.slots[i] = r.card(n)
		r.pool[n] -= 1
	r.slots[0].added = [P.REPAIR] # a badge applied before the new print
	r.rebuild()
	check(r.p.pieces[P.REPAIR]==4 and r.p.pieces[P.WAVE]==2 and r.p.pieces[P.COOL]==1,
			"the earlier Carapace transfer counts once and cooling stays on 19")
	check(86 in r.blocked and 144 in r.blocked and 6 in r.blocked and 3 in r.blocked,
			"no bypass of banned majors or pure minors")
	r = sample([19])
	check(r.award(19)=={P.HEAT:5,P.REPAIR:4} and r.uses[19]==1,"a cooling cycle banks both printed rewards")
	check(not r.p.active(P.REPAIR) and r.p.armor==P.ARMOR,"banked armor needs a second model")
	r.slots[1] = r.card(128)
	r.rebuild()
	check(r.p.active(P.REPAIR) and is_equal_approx(r.p.armor,112.4),"128 activates the exact banked amount")
	r.exchange(1,8)
	check(not r.p.active(P.REPAIR) and r.p.layers[P.REPAIR]==4 and r.p.armor==P.ARMOR,"cargo cannot spend or erase the bank")
	r.p.layers[P.HEAT] = P.LAYER_CAP
	r.p.layers[P.REPAIR] = P.LAYER_CAP-1
	check(r.award(19)=={P.REPAIR:1} and r.uses[19]==2 and r.gains[19]==10,"the per-recipient cap cannot erase the last armor grant")
	check(r.award(19).is_empty(),"no third trigger")

	r = sample([128,92,19,1,85,107,0,0,46])
	r.slots[1].added = [P.REPAIR] # A transferred badge on an earlier save.
	r.p.layers[P.REPAIR] = 50
	r.rebuild()
	check(r.p.advanced(P.HEAT) and r.p.pieces[P.REPAIR]==3 and r.p.armor_regen>0,
			"Frost Clip keeps its original tags and counts once toward repairs")
	check(r.exchange(2,8) and r.p.advanced(P.HEAT) and r.p.pieces[P.REPAIR]==2
			and is_equal_approx(r.p.armor,163.0) and r.p.armor_regen==0,
			"trading Melt Pact for Hot Belt keeps earned armor but gives up repair")
	check(r.exchange(1,9) and not r.p.active(P.REPAIR) and r.p.layers[P.REPAIR]==50,
			"one Cold Fuse alone cannot keep the bank active")

	r = sample([6,124,106,0,89,89])
	check(Run.Port.Departure.quote(r,6).grants.is_empty(),"one shield model twice is not two working sockets")
	r = sample([6,124,106,0,41,51])
	check(r.owns_slot(4) and not r.effect_enabled(41)
			and Run.Port.Departure.quote(r,6).grants=={P.FOLD:4,P.WAVE:1},
			"the engine supplies its badges even when the shield slot disables its extra shots")
	r = sample([6,41,106,0,41,51])
	check(not r.owns_slot(4) and Run.Port.Departure.quote(r,6).grants.is_empty(),
			"a second copy in the shield slot loses priority to the first")
	r = sample([6,124,106,0,89,51])
	r.events.temporary = [0]
	r.rebuild()
	var offer := Run.Port.Departure.quote(r,6)
	check(offer.grants=={P.FOLD:8,P.WAVE:2} and r.uses.is_empty(),"preview is per recipient and does not spend a launch")
	r.leave()
	check(r.p.layers[P.FOLD]==16 and r.p.layers[P.WAVE]==4 and r.uses.get(6)==1
			and r.events.repeats.get(6)==1,"124 repeats exactly the two quoted amounts")
	var layers := r.p.layers.duplicate()
	r.reset_battle()
	check(r.p.layers==layers and r.p.active(P.WAVE),"restarting the wave cannot repeat a launch")

	r = sample([39,129,5])
	r.p.free = 2
	check(r.refresh() and r.refresh(),"use two free refreshes")
	check(r.p.layers[P.WAVE]==4 and r.p.layers[P.FLAME]==8 and r.uses[39]==2
			and not r.flight_growth(39),"preflight grants spend the same two chances as combat")
	r = sample([34,166,110])
	r.reward(10)
	r.reward(10)
	check(r.uses.get(34)==1 and r.p.layers[P.REPAIR]==2 and r.p.advanced(P.REPAIR),
			"keeping a duplicate does not refresh model discovery")
	check(r.p.layers[P.ETCH]==8 and r.p.layers[P.ASH]==6,"the original purchase grants are preserved")

func late_bell() -> void:
	# The extra payout flattens near 60. A larger prior balance must never
	# leave a smaller one after arrival. Base grants still work above 60.
	for elite: bool in [false,true]:
		for case: Array in [[0,10,20],[40,50,60],[50,60,60],[51,60,61],
				[54,60,64],[55,60,65],[59,64,69],[60,65,70],[120,125,130],[998,999,999]]:
			var r := sample([33,88])
			if elite:
				r.slots[0] = r.card(33,true)
				r.pool[33] -= 2
				r.rebuild()
			r.p.layers[P.VOLLEY] = case[0]
			r.leave()
			check(r.p.layers[P.VOLLEY]==case[0],"Late Bell waits for arrival")
			r.enter()
			check(r.p.layers[P.TIME]==(12 if elite else 6) and r.uses.get(33)==1
					and r.p.layers[P.VOLLEY]==case[2 if elite else 1],
					"Late Bell at %d, elite %s"%[case[0],elite])
	var solo := sample([33,103])
	solo.leave()
	solo.enter()
	check(solo.p.layers[P.TIME]==6 and solo.p.layers[P.VOLLEY]==0,"inactive Volley cannot collect either grant")
	var other := sample([33,41])
	other.leave()
	other.enter()
	check(not other.uses.has(33) and other.p.layers[P.VOLLEY]==0,"must launch with a Chronos partner")

func layout() -> void:
	var r := sample([3,33,48,103,64,52,38,99],S.RELAUNCH,14)
	r.leave()
	r.enter()
	var prior := r.p.layers[P.TIME]
	check(r.use_strategy([6]),"mark clock for replay")
	r.leave()
	check(r.p.layers[P.TIME]==prior+50 and r.gains.get(33)==16,"five clocks and replay")
	check(r.gains.get(38)==24 and r.gains.get(48)==9 and r.gains.get(64)==12,"clock model and bay caps")
	var saved := r.p.layers.duplicate()
	r.reset_battle()
	check(r.p.layers==saved,"battle retry does not repeat launch")
	check(r.regroup() and r.berth.is_empty(),"return to the final port")
	r.exchange(3,4)
	r.leave()
	check(r.p.layers[P.TIME]==saved[P.TIME]-6,"same cards, different pair")
	check(not r.actions.assignment().is_empty(),"a final departure retains its assignment")
	r = sample([37,124,90,149,76,150,154,126],S.REMOTE)
	check(r.use_strategy([0,2]),"remote order")
	r.leave()
	check(r.p.layers[P.VOLLEY]==12 and r.p.layers[P.ASH]==12 and r.at(1)==124,"remote reads badges, physical partner replays")
	r = sample([37,90,149,126],S.GRADUATE)
	check(r.use_strategy([1]),"mark pupil")
	for i in 3:
		r.leave()
		r.enter()
	check(r.slots[1].elite and r.stock_count(1)==1 and r.triples==0,"one real pupil, no phantom stock")
	r = sample([6,45,79,61,51,106],S.PRISM)
	r.leave()
	check(r.tactics.get("flipped",false) and r.actions.battle(S.PRISM),"prism changes face on first six")
	r.enter()
	r.exchange(0,8)
	check(not r.actions.available() and not r.actions.battle(S.PRISM),"dropping a tier cannot farm both faces")
	r.exchange(0,8)
	r.leave()
	check(r.gains.get(45)==8 and r.gains.get(6)==5 and r.uses.get(6)==1,"held shield slots, one launch for both Prism and Tides")
	r = sample([6,0,0,0,1,2],S.PRISM,3)
	check(not r.use_strategy([4]) and r.p.funds==40 and r.at(4)==1,"odd docks cannot swap")
	r = sample([6,0,0,0,1,2],S.PRISM,4)
	r.p.funds = 1
	check(r.actions.status(r.actions.options())=="资金不足" and not r.use_strategy([4]),"one credit cannot buy a prism")
	r.p.funds = 40
	check(r.actions.verb()=="花 2 点资金发动","prism label reflects the real cost")
	check(r.use_strategy([4]) and r.belongs(4,P.FOLD) and r.p.funds==38 and not r.events.has("sold"),"swap with stock, no sale")
	r = sample([1],S.RELIEF,3)
	r.enter()
	check(r.at(8)==Run.TRANSFER and r.pending.is_empty(),"strategy grants a stored token without a choice")
	var badge: int = r.slots[8].badge
	r.leave()
	r.enter()
	check(r.at(8)==Run.TRANSFER and r.slots[8].badge==badge,"unspent token keeps its faction")
	r = sample([117,125,86],S.TRAIN)
	r.slots[1].elite = true
	r.rebuild()
	check(not r.use_strategy([0]),"no wasted drill on an already capped fifth trick")

func relay_descriptions() -> void:
	var english := Forecast.L.english
	for ids: Array in [[123,10,16],[124,3,6],[125,1,2],[125,1,3]]:
		var r := sample(ids,S.REMOTE)
		check(r.use_strategy([0,2]),"link a second partner for %d"%ids[0])
		for lang: bool in [false,true]:
			Forecast.L.english = lang
			var text := Forecast.mode(r,ids[0])
			check(Forecast.L.t(Run.DATA[ids[1]].name) in text,"the paired berth still contributes to "+text)
			var linked := Forecast.L.t(Run.DATA[ids[2]].name)
			if ids==[125,1,3]:
				check(linked not in text and r.trigger_limit(1)==7,"a launch effect cannot hide a working combat partner")
			else: check(linked in text,"show the second eligible module in "+text)
	Forecast.L.english = english

func carry_rolls() -> void:
	for spend in 3:
		var r := Run.new()
		r.set_bans([1,2,3,7,8,10,16])
		r.choose_strategy(S.SUPPLY)
		r.enter()
		r.slots[0] = r.card(134,true)
		r.rebuild()
		r.refresh()
		check(r.p.free==3,"two Mailbag rolls plus one local Supply roll")
		r = Save.restore(Save.capture(r,"dock"))
		for i in spend: r.refresh()
		var expected := 2 if spend<2 else 1
		r.leave()
		r = Save.restore(Save.capture(r,"battle"))
		r.reset_battle()
		r.enter()
		check(r.p.free==expected,"spend local roll first and keep bank on reload")
		r.leave()
		r.enter()
		check(r.p.free==expected,"unused rolls survive a second dock")
		var money := r.p.funds
		r.refresh()
		check(r.p.free==expected-1 and r.p.funds==money and r.gains[134]==6,"carried roll triggers next dock's first free reward")
	var pair := sample([5,139])
	check(pair.p.active(P.ASH) and not pair.p.active(P.FLAME),"two tier-one modules activate Ash without a major faction")

func shops() -> void:
	carry_rolls()
	var r := sample([11,29,134,39,142,144],S.SUPPLY)
	r.refresh()
	check(r.p.free==2 and r.p.layers[P.LUCK]==3,"both gifts wait for an actual free roll")
	r.refresh()
	check(r.p.layers[P.FLAME]==7 and r.p.free==1,"free roll resolves both hooks")
	r.refresh()
	check(r.p.layers[P.FLAME]==11 and r.triggers_left(39)==0,"one gift, shared cap")
	r = sample([53,131,18,1],S.TRADE)
	r.leave()
	r.enter()
	r.exchange(3,8)
	r.replace_offer(0,16)
	check(r.use_strategy([8,0]) and r.at(8)==16 and r.offers[0]==1 and not r.p.layers[P.RAM],"exchange without sale")
	check(not r.use_strategy([8,0]),"only one exchange per port")
	r.leave()
	check(not r.p.layers[P.RAM],"removal alone is not a replacement")
	r = sample([1,90],S.FURNACE)
	r.replace_offer(0,19)
	check(r.price(0)==2,"first red discount")
	r.buy(0)
	r.replace_offer(1,19)
	check(r.price(1)==3,"discount spent once")
	r = sample([144],S.DELIVERY)
	r.tier = 2
	r.upgrade()
	check(r.p.layers[P.WAVE]==7 and r.offers.any(func(n: int) -> bool: return n>0 and P.TIME in r.available_tags(n)),"tier delivery")
	r = sample([],S.ANALYSIS)
	r.replace_offer(0,10)
	r.buy(0)
	check(r.offers[0]>0 and r.offers[0]!=10 and r.DATA[r.offers[0]].tier==1 and r.price(0)==1,"same tier refill")

func saved_orders() -> void:
	for id in range(1,S.CARDS.size()):
		if not S.valid(id): continue
		var r := Run.new()
		r.mode = Run.Mode.AUTO
		r.set_bans([1,2,3,7,8,10,16])
		check(r.choose_strategy(id) and not r.choose_strategy(id),"strategy is permanent")
		r.enter()
		if id==S.FOCUS:
			var ids := [5,11,105,139]
			for i in ids.size():
				var n: int = ids[i]
				r.slots[i] = r.card(n)
				r.pool[n] -= 1
			r.rebuild()
			check(r.use_strategy([1]) and r.use_strategy([0]),"focus can change target")
			check(not r.actions.forecast([0]).is_empty() and r.p.layers[P.FLAME]==0,"focus preview grants nothing")
		r.events["receipt"] = true
		var d := Save.capture(r,"dock")
		var copy := Save.restore(d)
		check(copy!=null and copy.strategy==id and copy.defense==S.limit(id) and copy.events.has("receipt"),"saved order %d"%id)
		if id==S.FOCUS and copy!=null:
			copy.leave()
			copy.reset_battle()
			check(copy.p.layers[P.FLAME]==5 and copy.p.layers[P.ASH]==5 and copy.p.layers[P.FUEL]==0,"saved focus applies once to final target")
		d.defense = S.limit(id)+1
		check(not Save.valid(d),"reject defense overflow")

func layers_and_costs() -> void:
	const Forecast := preload("res://src/ui/DockForecast.gd")
	for threshold: int in [0,24,25,50]:
		var r := sample([54,61,160,22,6,30,45])
		r.p.layers[P.SHARE] = threshold
		r.award(54)
		check(r.p.layers[P.FOLD]==3 and r.p.layers[P.SHARE]==threshold+3,"no research bonus per trigger")
		var gift := 1+int((threshold+3)/25)
		r.settle()
		check(r.p.layers[P.SHARE]==threshold+3+gift,"research includes itself exactly once")
	for rolls in 5:
		for repeat: bool in [false,true]:
			var r := sample([159,124 if repeat else 0,134,7])
			r.p.free = rolls+1
			for i in rolls: r.refresh()
			var prior: int = r.p.layers[P.LUCK]
			var predicted := Forecast.departure(r)
			check(r.p.free==1,"forecast is isolated")
			r.leave()
			check(r.p.free==1 and r.p.layers[P.LUCK]==prior+rolls*(8 if repeat else 4),"counts used free refreshes without spending the remainder")
			check(predicted.p.free==r.p.free and predicted.gains==r.gains,"forecast and launch agree")
	var tank := sample([141,23,0,0,0,0,0,0,15])
	tank.settle()
	check(tank.p.layers[P.FUEL]==9,"Light Tank counts each empty slot including an odd one")
	var blocked := sample([135])
	blocked.p.layers[P.FOLD] = 999
	blocked.settle()
	check(blocked.events.balance==40 and blocked.events.payments.is_empty(),"failed reward has no cost")

func crew_timing() -> void:
	const Board := preload("res://src/ui/DockStrategy.gd")
	var r := sample([16,124,123,135,33,7,42,59],S.VETERANS)
	var board := Board.new()
	board.open(r)
	check(r.actions.options().is_empty() and board.rows.size()==8,"all eight dock-only models can be inspected but none can be paid for")
	for i in 8:
		board._step(r,i)
		check(board.preview and not r.use_strategy([i]) and r.p.funds==40 and not r.events.has("done"),"invalid medal is free %d"%i)
	r = sample([86,81,127,95,79,39,125,161],S.VETERANS)
	board.open(r)
	for i in 8:
		board._step(r,i)
		check([i] in r.actions.options() and board.preview,"combat, mixed and combat relay can be promoted %d"%i)
		var values: Array = [["1.2","2.4"],["24","48"],["1.5","3"],["15","10"],["+9","+18"],["+4","+8"],["1","2"],["+3","+6"]][i]
		for value: String in values: check(value in board.preview,"show actual combat difference %s"%value)
	check("+16" not in Board.medal_effect(r,r.actions.forecast([4])),"no temporary improvement to the launch half")
	check(r.use_strategy([4]) and r.quality(79)==1 and r.p.funds==39,"the medal waits until settlement")
	r.leave()
	check(r.gains.get(79)==8 and r.quality(79)==2 and r.stack_value(79)==18 and not r.slots[4].elite,
			"normal departure, elite in combat only")
	r.enter()
	check(r.quality(79)==1 and not r.events.has("temporary"),"medal expires on return")
	r = sample([86,86,2,41,39,16,124,125],S.VETERANS)
	r.uses[39] = 2
	check([0] in r.actions.options() and [3] in r.actions.options() and [7] in r.actions.options() and not r.use_strategy([1])
			and not r.use_strategy([2]) and not r.use_strategy([4]),"non-owner, misplaced and exhausted hybrid reject without cost")
	r.exchange(2,4)
	check(r.use_strategy([4]) and r.p.funds==39,"correcting the socket restores eligibility")
	for start: int in [12,13,14,15]:
		r = sample([16,124,81,86,127],S.GRADUATE,start)
		board.open(r)
		board._step(r,0)
		check(r.actions.forecast([0])=={"remaining":3,"wave":start+3} and ("无法毕业" in board.preview)==(start>12),
				"last useful start is dock twelve, with no hard ban %d"%start)
		check(r.use_strategy([0]),"a normal dock item can still graduate")
		for wave in range(start+1,16):
			r.leave()
			r.enter()
			var done := wave-start
			if done==3:
				check(r.slots[0].elite and r.tactics.graduate and r.pending.is_empty() and not r.triples,"permanent elite by wave 15 without discovery")
				continue
			var line := Forecast.refit(r,0,8)
			check(r.actions.graduation()=={"remaining":3-done,"wave":start+3} and ("%d 课"%done) in line
					and ("%d 课"%done) in Forecast.sale(r,0)[2] and "失去" not in Forecast.refit(r,0,1),
					"only leaving the fitted set sacrifices the completed lessons")
			check(r.slots[0].pupil and r.tactics.lessons==done and not r.slots[0].elite,"preview never changes attendance or rank")

func refit_links() -> void:
	var r := sample([20,32,47,91,2,131,81,115,127],S.SALVAGE)
	r.tactics.flipped = true
	check(r.p.shield==108 and r.p.armor==108 and r.actions.battle(S.SALVAGE),"six Vanguard, four Carapace and two Tides")
	var original := r.stock_rng.state
	var lost := Forecast.preview(r)
	var kept := Forecast.preview(r)
	check(lost.exchange(8,5) and lost.p.shield==54 and not lost.actions.battle(S.SALVAGE)
			and not lost.actions.before_flip(S.SALVAGE),"losing Vanguard drops conversion without reopening the shop bonus")
	check(kept.exchange(8,6) and kept.p.advanced(P.WAVE) and kept.actions.battle(S.SALVAGE)
			and not kept.has(81),"can give up the repair trigger and keep the specialization")
	check(r.at(5)==131 and r.at(6)==81 and r.at(8)==127 and r.p.shield==108 and r.stock_rng.state==original,
			"forecast never mutates the loadout or RNG")
	check("6 → 5" in Forecast.sale(r,5)[2] and "5 → 6" in Forecast.transfer(lost,P.RAM,6)[1],"original single-line sale and transfer counts")
	check(lost.add_badge(6,P.RAM) and lost.p.shield==108 and lost.actions.battle(S.SALVAGE),"transfer can recover the sixth badge")
	for id in range(S.FURNACE,S.PRISM+1):
		r = sample([],id)
		var t := S.faction(id)
		var index := 0
		for n: int in Run.DATA:
			if t not in Run.DATA[n].tags or P.SEAT in Run.DATA[n].tags: continue
			r.slots[index] = r.card(n)
			index += 1
			if index==6: break
		r.rebuild()
		var q := Forecast.departure(r)
		check(q.actions.battle(id) and not r.tactics.has("flipped"),"first launch forecast is provisional %d"%id)
		r.tactics.flipped = true
		check(r.exchange(5,8) and not r.actions.battle(id) and not r.actions.before_flip(id)
				and not Forecast.departure(r).actions.battle(id),"losing sixth piece suspends the specialization %d"%id)
		check(r.exchange(8,5) and r.actions.battle(id),"sixth piece restores it %d"%id)
	r = sample([75,20,32,47,91,81,0,0,57])
	check(Forecast.sources(r,P.RAM)==Vector3i(5,0,1),"Honor and native badge on the same copy")
	var last := Forecast.refit(r,0,9)
	for t in 6: check(P.NAMES[t] in last,"last Honor shows affected core %d"%t)
	check("6 → 4" in last and Forecast.split_label(r,P.RAM)=="5/0/1","dual contribution is visible")
	r.exchange(8,6)
	check(Forecast.sources(r,P.RAM)==Vector3i(5,0,1) and "6 → 5" in Forecast.refit(r,0,9),"second Honor does not double stack")
	check(r.add_badge(5,P.RAM) and Forecast.sources(r,P.RAM)==Vector3i(5,1,1),"transfer is separate")
	r = sample([24,24,0,0,0,0,0,0,41,74])
	check(r.p.active(P.SOLO) and r.p.count_for(P.SOLO)==1,"duplicate Solo model counts once")
	for i: int in [8,9]:
		var second := Forecast.preview(r)
		check(second.exchange(i,2) and not second.p.active(P.SOLO),"second Solo model disables bonus")
		check(second.sell(2) and second.p.active(P.SOLO),"sale restores single Solo model")

func tide_reservations() -> void:
	for elite: bool in [false,true]:
		for funds in range(9):
			var r := sample([79,135,20,32,2,0,0,0,118])
			var k := 2 if elite else 1
			for i: int in [0,1,8]: r.slots[i].elite = elite
			r.rebuild()
			r.p.funds = funds
			var normal := Forecast.departure(r)
			check(not r.reserving_tide() and r.toggle_tide()==(funds>=2),"hold is opt-in and needs two credits")
			var plan := Forecast.departure(r)
			check(r.p.funds==funds and r.uses.is_empty() and r.gains.is_empty(),
					"forecast and eligibility are read only")
			if funds==5:
				check(normal.p.layers[P.FOLD]==6*k and normal.p.layers[P.RAM]==16*k and normal.events.payments=={135:1,118:4},
						"default ballast then two yard grants")
				check(plan.p.layers[P.FOLD]==14*k and plan.p.layers[P.RAM]==8*k and plan.events.payments=={135:1,118:2},
						"reserve transfers exactly one purchase to Low Tide")
			if funds==2: check(plan.events.payments.is_empty() and plan.p.layers[P.FOLD]==8*k,"no paid launch eats the reserve")
			if funds>=7: check(normal.gains==plan.gains and normal.events.payments==plan.events.payments,"both plans saturate together")
			r.leave()
			check(r.p.layers==plan.p.layers and r.events.balance==plan.events.balance and r.events.payments==plan.events.payments
					and r.p.funds==0 and (funds<2 or r.events.balance>=2),"actual departure matches the forecast")
			r.enter()
			check(not r.reserving_tide(),"no hold carried to the next port")
	var r := sample([79,135,20,32,2,0,0,0,118])
	r.p.funds = 5
	check(r.toggle_tide() and r.pay(4),"a hold never freezes shop credit")
	r.settle()
	check(r.events.payments=={135:1} and not r.gains.has(79) and r.events.balance==0,"underfunded hold falls back to normal order")
	r = sample([135,124,79],S.RELAUNCH)
	r.slots[1].elite = true
	r.p.funds = 4
	check(r.use_strategy([0]) and r.toggle_tide(),"stack both repeat sources")
	r.settle()
	check(r.events.balance==2 and r.events.payments=={135:2} and r.gains[135]==12 and r.gains[79]==8
			and r.events.repeats=={135:1},"even an elite relay and a strategy cannot spend held credits")
	r = sample([118,124,79,2,20],S.RELAUNCH)
	r.p.funds = 3
	check(r.use_strategy([0]) and r.toggle_tide(),"protect against a two-credit repeat")
	r.settle()
	check(r.gains=={79:8} and not r.events.has("repeats") and r.events.balance==3,"failed first launch cannot be repeated")
	r = sample([79,124],S.RELAUNCH)
	r.p.funds = 2
	check(r.use_strategy([0]) and r.toggle_tide(),"repeat the free grant")
	r.settle()
	check(r.events.balance==2 and r.gains[79]==24,"a successful free Low Tide can still repeat")
	r = sample([79,135])
	r.p.layers[P.FOLD] = 998
	check(not r.toggle_tide(),"earlier producer fills the last layer before Low Tide")
	r.p.funds = 2
	check(r.toggle_tide() and r.toggle_tide() and not r.reserving_tide(),"user can enable and cancel when holding would avoid the cap")
	r.p.layers[P.FOLD] = 999
	check(not r.toggle_tide(),"a capped grant cannot reserve")
	r = sample([0,0,0,0,0,0,0,0,79])
	check(not r.toggle_tide(),"storing Low Tide never reserves funds")

func layers_of_rules() -> void:
	const Ship := preload("res://src/rules/ShipStats.gd")
	const Factions := preload("res://src/factions/FactionStats.gd")
	var base := Ship.new()
	var factions := Factions.new()
	factions.compile_stats()
	check(base.shot(false)==factions.shot(false) and base.fire_rate(true)==factions.fire_rate(true),"empty build preserves ship defaults")
	var modifiers := {}
	for n: int in Run.DATA:
		var spec: Dictionary = Run.DATA[n]
		if spec.has("modifier"):
			check(spec.modifier in P.MODIFIERS and not modifiers.has(spec.modifier),"unique loadout modifier %d"%n)
			modifiers[spec.modifier] = n
		if spec.has("goal"): check(spec.has("target") and not spec.has("when"),"flight reward has a trigger %d"%n)
		if Run.launch_growth(n): check(spec.has("target"),"launch reward has a target %d"%n)
	check(modifiers.size()==P.MODIFIERS.size(),"every persisted modifier has a supplier")
	var r := sample([56,31,19,35,78])
	r.p.layers[P.COOL] = 40
	r.p.layers[P.FUEL] = 40
	r.rebuild()
	var prior := r.p.shot(true)
	r.slots[0] = {}
	r.rebuild()
	check(r.p.bridge_rank==0 and r.p.shot(true)<prior,"removing a module drops its modifier")

func strategy_orders() -> void:
	var samples := {
		S.TRAIN:[2,[24,51,30]],S.RELAUNCH:[3,[3,33]],S.RETEST:[2,[16]],
		S.VETERANS:[2,[24,51]],S.TRADE:[2,[3,103]],S.FOCUS:[2,[24,51,30]],
		S.REQUISITION:[12,[24,51,30]],
		S.REMOTE:[2,[37,3,90,149,15]],S.GRADUATE:[3,[90,149]],
		S.PRISM:[4,[0,0,0,0,3]]}
	for id in range(1,S.CARDS.size()):
		if not S.valid(id): continue
		var fixture: Array = samples.get(id,[3,[]])
		var r := sample(fixture[1],id,fixture[0])
		if id==S.TRADE: r.replace_offer(0,16)
		for i: int in fixture[1].size():
			if r.at(i):
				r.slots[i].sortie = r.wave-1
				r.slots[i].position = i
		var card := r.actions.preview()
		var choices := r.actions.options()
		check(card.id==id and card.active==samples.has(id),"spec %d"%id)
		check(card.active==(not choices.is_empty()),"options %d"%id)
		if choices.is_empty():
			check(not r.use_strategy([]),"refuse empty order %d"%id)
		else:
			var stock := r.stock_rng.state
			var funds := r.p.funds
			var info := r.actions.forecast(choices[0])
			check(not info.is_empty() and r.stock_rng.state==stock and r.p.funds==funds,"preview %d"%id)
			check(r.use_strategy(choices[0]) and funds-r.p.funds==card.cost,"order %d"%id)
		r.settle()
		check(r.strategy==id and r.defense_limit()==S.limit(id) and r.defense==r.defense_limit(),"standard settlement %d"%id)

func _ready() -> void:
	crew_timing()
	refit_links()
	tide_reservations()
	strategy_orders()
	layers_of_rules()
	layers_and_costs()
	obtain()
	survival_growth()
	late_bell()
	layout()
	relay_descriptions()
	shops()
	saved_orders()
	finish_suite()
