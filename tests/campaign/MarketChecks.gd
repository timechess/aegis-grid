extends "res://tests/fixtures/TestSuite.gd"

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Forecast := preload("res://src/ui/DockForecast.gd")
const L := Forecast.L

func build(parts: Dictionary, elite := false) -> Run:
	var r := Run.new()
	for i: int in parts: r.slots[i] = r.card(parts[i],elite)
	r.p.rng.seed = 522
	r.fleet_rng.seed = 7761
	r.enter()
	return r

func distribution() -> void:
	var unique := {}
	for n: int in Run.DATA:
		var d: Dictionary = Run.DATA[n]
		var tags: Array = d.tags
		if d.get("consume",false):
			check(tags.is_empty(),"a consumable has no protocol "+str(n))
			if n==Run.TRANSFER: check(d.tier==6 and d.stored,"dynamic credential")
		else:
			check(tags.size() in [1,2,3] and tags.all(func(t: int) -> bool: return t>=0 and t<P.NAMES.size()),"valid printed badges "+str(n))
		if d.kind=="战力":
			check(d.role in ["生存续航","协议强化","战力终端"],"combat design role "+str(n))
		check(not d.has("part"),"no module class tied to a socket "+str(n))
		check(not unique.has(d.name),"duplicate name "+str(n))
		unique[d.name] = true
		check(d.normal.ends_with("。") and d.elite.ends_with("。") and (d.normal!=d.elite or d.get("stored",false) or d.get("instant",false) or d.get("elite_cd",d.cd)<d.cd),"complete effect and upgrade "+str(n))
		check((d.kind=="叠层")==(d.has("target") or d.has("relay")),"one purpose "+str(n))
		if d.has("target"):
			var limit: int = maxi(1,d.cap)
			check((d.cap==0)==(d.get("when","") in ["obtain","receive"] or n==77),"uncapped acquisitions and new-item sales "+str(n))
			check(limit>0 and d.amount>0 and (d.target<0 or d.target in tags),"valid award "+str(n))
		if not tags.is_empty():
			if tags[0]<6:
				check((P.REPAIR in tags)==(n in [19,20,34,47,91,92,110,128,166])
						and (P.WAVE in tags)==(n in [2,3,6,39,60,95,106,108,109,129]),"defensive badges on the designated major models only")
			elif P.REPAIR in tags or P.WAVE in tags:
				check((P.AIM in tags or P.VOLLEY in tags or P.ASH in tags)==(n in [157,161]),"dedicated bridges between offensive and defensive small factions")

func subsets(start: int, stop: int, size_: int) -> Array:
	if not size_: return [[]]
	var groups := []
	for first in range(start,stop-size_+1):
		for rest: Array in subsets(first+1,stop,size_-1):
			groups.append([first]+rest)
	return groups

# Exercise the actual stock and badge lists for every possible restriction screen.
# Compute the expected rule from the full list, independently of tag order.
func pools() -> void:
	var combinations := 0
	var stranded := 0
	var films_removed := 0
	var etch_bans := 0
	var minimum := Run.DATA.size()
	var maximum := 0
	var carry := 0
	var largest := 0
	var minors := subsets(6,18,4).filter(func(ids: Array) -> bool: return P.SEAT not in ids and P.SOLO not in ids)
	for major_set: Array in subsets(0,6,3):
		for minor_set: Array in minors:
			var banned := major_set+minor_set
			if not Run.Stock.valid_bans(banned):
				check(false,"rejected legal ban list "+str(banned))
				return
			var r := Run.new()
			r.set_bans(banned)
			var targets := [10,16,122,132,139,145].filter(func(n: int) -> bool: return n not in r.blocked)
			var enabled := not targets.is_empty()
			if P.ETCH in banned: etch_bans += 1
			if not enabled:
				stranded += 1
				if 123 not in r.blocked: films_removed += 1
			if Run.Stock.replay_targets(banned)!=targets or Run.Strategy.selectable(Run.Strategy.RETEST,banned)!=enabled \
					or r.in_supply(123)!=(enabled and 123 not in r.blocked) or not r.in_supply(28):
				check(false,"permanent replay and neutral voucher eligibility %s"%[banned])
				return
			for t: int in banned:
				var excluded: int = r.excluded[t].size()
				if t<6 and excluded!=[13,13,12,13,13,13][t]:
					check(false,"wrong exclusion count for "+str(banned))
					return
				if t>=6: largest = maxi(largest,excluded)
			var opened := Run.DATA.size()-r.blocked.size()
			minimum = mini(minimum,opened)
			maximum = maxi(maximum,opened)
			combinations += 1
			for n: int in Run.DATA:
				var card: Dictionary = Run.DATA[n]
				var major := -1
				var open: bool = card.get("consume",false)
				var limited := false
				for t: int in card.tags:
					if t<6: major = t
					elif t in banned: limited = true
					else: open = true
				if major>=0: open = major not in banned
				if open and limited: carry += 1
				var stock: int = Run.Stock.supply(n) if open else 0
				if (n in r.blocked)==open or r.pool[n]!=stock or r.available_tags(n)!=(card.tags if open else []):
					check(false,"pool or missing minor %s #%d"%[banned,n])
					return
	check(largest==11 and 360.0/largest>=30,"densest minor exclusion list fits the panel")
	check(combinations==4200 and carry>0,"all choices of three majors and four minors")
	check(etch_bans==2100 and stranded==28 and films_removed==24,"only stranded films removed from otherwise valid supply")
	check(minimum==81 and maximum==95,"restricted supply includes all six consumables")
	print("Market pools ",combinations," inventories, ",minimum,"..",maximum," models, ",carry," retained restricted minors")

# Advance all fifteen ports with active major and Share badges. Earn nothing
# without an actual producer, even at full strength and with money left over.
func no_passive_growth() -> void:
	for t in 6:
		var r := Run.new()
		r.fleet_rng.seed = 413+t
		r.stock_rng.seed = 953+t
		var slot := 0
		for n: int in Run.DATA:
			var item: Dictionary = Run.DATA[n]
			if item.kind!="战力" or t not in item.tags: continue
			r.slots[slot] = r.card(n)
			slot += 1
			if slot==6: break
		r.slots[8] = r.card(73)
		r.slots[9] = r.card(145)
		r.p.layers[t] = 200
		r.p.layers[P.SHARE] = 80
		for wave in range(1,16):
			r.enter()
			r.leave()
			var gift := r.p.gift_layers()
			check(r.wave==wave and r.p.active(t) and r.p.active(P.SHARE) and r.p.layers[t]==r.p.layers[P.SHARE]+120 and gift>0 and r.gains.is_empty(),"only departure Research growth %d wave %d"%[t,wave])
	# These three specify no slot conditions. Moving the same cards can
	# neither grant a matching bonus nor alter a ram's damage.
	var parts := [20,63,114]
	var base := build({0:parts[0],1:parts[1],2:parts[2]})
	base.p.layers[P.RAM] = 200
	base.rebuild()
	var amount := base.p.ram(base.p.shield)
	for i in 8:
		for j in 8:
			if j==i: continue
			for k in 8:
				if k==i or k==j: continue
				var other := Run.new()
				other.slots[i] = other.card(parts[0])
				other.slots[j] = other.card(parts[1])
				other.slots[k] = other.card(parts[2])
				other.p.layers[P.RAM] = 200
				other.rebuild()
				if other.p.armor!=base.p.armor or not is_equal_approx(other.p.ram(other.p.shield),amount):
					check(false,"slot bonus on unconditional cards %s"%[[i,j,k]])
					return
	check(amount>0,"unconditional placement permutations")

func economy(elite: bool) -> void:
	var q := 2 if elite else 1
	var r := build({6:7},elite)
	r.p.funds = 10
	for j in 2:
		for k in 3-q: r.refresh()
		check(r.p.free==1 and r.paid_rolls==(j+1)*(3-q),"7 paid only")
		var balance := r.p.funds
		r.refresh()
		check(r.p.free==0 and r.p.funds==balance and r.refunds==j+1,"7 free refresh")
	for k in 3-q: r.refresh()
	check(not r.p.free and r.uses[7]==2,"7 wave cap")
	r = build({4:8,5:14,8:26},elite)
	check(r.p.funds==4+q and r.earnings()==q,"8 full bay")
	check(r.sale_bonus(4)==1,"14 does not pay for a non-Vanguard model")
	r.exchange(5,9)
	r.slots[10] = r.card(2,elite)
	r.slots[11] = r.card(114)
	r.slots[12] = r.card(75)
	r.rebuild()
	var gain := (3 if elite else 1)+3
	check(r.sell_value(10)==gain,"14 and 26 stack from cargo at fixed prices")
	r.sell(10)
	check(r.p.funds==4+q+gain and r.earnings()==q+3,"sale base is not income")
	check(r.uses.get(14)==1 and r.sale_bonus(11)==(3 if elite else 0),"only elite 14 and 26 pay twice")
	r.sell(11)
	check(not r.sale_bonus(12) and r.uses.get(26)==q and r.uses.get(14)==q,"third sale returns to base value")
	r = build({8:8,4:14,5:86},elite)
	check(not r.earnings(),"8 cargo inactive")
	r.exchange(8,5)
	check(not r.earnings() and not r.sale_bonus(5),"8 cannot pay after arrival and is not Vanguard")
	check(not Run.DATA.has(13),"retired ID stays vacant")
	r = build({8:40},elite)
	r.p.funds = 12
	check(not r.pay(13) and not r.progress.has("ledger"),"40 failed spend excluded")
	r.pay(5)
	check(not r.uses.has(40),"no accidental fifth-credit rebate")
	r.refresh()
	check(r.p.funds==6+q and r.uses[40]==1,"40 partial and roll")
	r.upgrade()
	check(r.p.funds==2+q and r.uses[40]==1 and r.spent==10,"40 counts upgrade in the next block")
	r.pay(2)
	check(r.p.funds==q*2 and r.uses[40]==2 and r.spent==12,"40 pays on two full blocks")
	r.p.funds = 20
	r.pay(15)
	check(r.p.funds==5,"40 capped")
	r = build({8:50},elite)
	r.tier = 6
	r.offers.assign([78,78,72,85])
	check(r.price(0)==4-q,"50 active in cargo")
	r.exchange(8,6)
	check(r.price(0)==4-q and r.price(2)==4-q,"50 works from any fitted slot")
	r.p.funds = 0
	r.buy(2)
	check(r.price(2)==4-q and not r.uses.has(50),"failed purchase preserves the pass")
	r.p.funds = 10
	r.buy(2)
	check(r.price(0)==4-q and r.refunds==q and r.progress.get("50:saved")==q and r.p.funds==6+q,"one discount remains")
	r.buy(0)
	r.exchange(6,0)
	check(r.price(1)==4 and r.uses[50]==2,"moving the pass cannot renew it")
	r.leave()
	r.enter()
	check(r.quoted(72)==4-q,"50 resets next port")
	r = build({4:50},elite)
	r.offers.assign([72,78])
	r.discounts[0] = 1
	check(r.price(0)==3-q,"50 after stock discount")
	r.buy(0)
	check(r.progress.get("50:saved")==q and r.refunds==q+1 and r.price(1)==4-q,"50 receipt excludes the shelf discount")
	r = build({0:50},elite)
	r.offers.assign([4,78])
	r.buy(0)
	check(r.pending.size()==1 and not r.uses.has(50) and r.price(1)==4-q,"50 instant purchase at the floor preserves the pass")

func consumable_sources() -> void:
	const ITEMS := [4,28,42,59,82,Run.TRANSFER]
	var r := Run.new()
	# Covers every former printed badge, including the Recast's core.
	r.set_bans([0,1,3,6,7,12,16])
	r.stock_rng.seed = 18501
	for id: int in ITEMS:
		for n: int in r.pool: r.pool[n] = 0
		r.pool[id] = 2
		r.tier = Run.DATA[id].tier
		check(r.shop_draw(1)==[id] and r.available_tags(id).is_empty(),"single stock item is purchasable %d"%id)
		for t in P.NAMES.size():
			check(r.eligible_cards(0,[t],[],true).is_empty(),"no consumable in a directed draw")
			check(id not in r.faction_stock(t)[r.tier-1],"no consumable on protocol charts")
		if r.tier>1: r.tier -= 1
		if Run.DATA[id].tier>1: check(r.shop_draw(1).is_empty(),"tier gate retained")
		var before := r.stock_rng.state
		r.discover()
		check(r.pending.is_empty() and r.pool[id]==2 and r.stock_rng.state==before,"discovery skips unaffiliated stock %d"%id)
	# With two picks remaining, keep the last valid offer and only replace
	# the missing pick. No fallback to the neutral item at the same tier.
	for pair: Array in [[42,29,30],[59,52,57]]:
		for n: int in r.pool: r.pool[n] = 0
		for n: int in pair: r.pool[n] = 3
		r.tier = Run.DATA[pair[0]].tier-1
		r.pending.append({"type":0,"choices":[pair[0],pair[1]],"left":2})
		r.refresh_discovery()
		check(r.pending.front().choices==pair.slice(1) and r.pending.front().left==2,"valid picks survive a discovery refresh")
		r.pool[pair[2]] = 0
		r.refresh_discovery()
		check(r.pending.front().choices==[pair[1]] and r.pending.front().left==1,"exhaustion reduces picks without leaking consumables")
		r.pool[pair[1]] = 0
		r.refresh_discovery()
		check(r.pending.is_empty() and r.pool[pair[0]]==3,"a depleted pool cannot trap the player")
		r.pending.append({"type":0,"choices":[pair[0]],"left":1})
		r.choose(0)
		check(r.pending.is_empty() and r.last_discovery==0 and r.space()==8 and r.pool[pair[0]]==3,"stale picks cannot award consumables")

func star_chart() -> void:
	var r := build({6:50})
	r.tier = 2
	r.offers.assign([4,0,0])
	for n: int in r.pool: r.pool[n] = 0
	r.pool[55] = 5
	r.pool[1] = 8
	r.blocked[1] = true
	var balance := r.p.funds
	r.buy(0)
	check(r.pending.is_empty() and r.offers[0]==4 and r.p.funds==balance and not r.uses.has(50),"4 no over-tier or blocked options, no charge")
	r.pool[5] = 1
	r.pool[4] = 3
	r.buy(0)
	check(r.pending.size()==1,"4 lower tiers and instant stock remain available")
	if r.pending.is_empty(): return
	var choices: Array = r.pending[0].choices
	check(choices.size()==2 and 5 in choices and 4 in choices and r.pool[5]==1 and r.pool[4]==4,"4 unique shop models, no reservation before picking")
	r.choose(choices.find(4))
	check(r.offers[0]==4 and r.price(0)==1 and r.receipts[0]==4 and r.pool[4]==3 and r.pool[5]==1,"4 instant stocked in original berth")
	r = build({0:1})
	r.tier = 6
	r.offers.assign([4,0,0])
	for n: int in r.pool: r.pool[n] = 0
	r.pool[Run.TRANSFER] = 2
	r.buy(0)
	check(r.pending.size()==1 and r.pending[0].choices==[Run.TRANSFER],"4 can list a single available model")
	r.choose(0)
	check(r.offers[0]==Run.TRANSFER and r.offer_tags(0).is_empty() and r.badges[0] in r.transfer_pool() and r.price(0)==3,"Star Chart discounts a certificate with a valid grant")

func docking() -> void:
	var r := build({})
	for t in range(1,16):
		check(r.p.funds==mini(10,3+t) and r.cost==maxi(0,5-t),"allowance and upgrade decay")
		r.leave()
		if t<15: r.enter()
	r = build({0:1,1:85,2:85,3:1})
	check(r.p.pieces[P.HEAT]==2 and r.owners.size()==2 and r.p.armor==100,"one model once, no placement power")
	r.award(1,9)
	check(r.p.layers[P.HEAT]==6 and r.gains[1]==6,"no partner multiplier")
	r = build({0:1,1:85,2:5,3:105,4:86,5:18,6:19,7:92})
	var stats := [r.p.armor,r.p.shield,r.p.trail,r.p.shot(false),r.p.duration]
	for a in 8:
		r.exchange(a,a^2)
		check(stats==[r.p.armor,r.p.shield,r.p.trail,r.p.shot(false),r.p.duration],"neutral positions "+str(a))
	for elite: bool in [false,true]:
		var q := 2 if elite else 1
		r = build({6:70,7:85,8:7,9:55},elite)
		r.sell(8)
		check(not r.p.layers[P.HEAT],"70 no sale of low-tier fodder")
		r.sell(9)
		check(r.p.layers[P.HEAT]==(14 if elite else 7),"70 eligible sale to actual partner")
		r = build({0:1,1:85,6:83,7:122},elite)
		r.leave()
		check(not r.p.layers[P.SHARE],"83 one active minor insufficient")
		r = build({0:1,1:85,2:145,3:5,6:83},elite)
		r.leave()
		check(not r.uses.has(83),"83 requires three active stackable minor factions")
		r = build({0:24,1:85,2:136,8:73},elite)
		r.p.funds = 14
		r.dispatch(73,P.AIM)
		r.p.free = 1
		r.refresh()
		check(r.p.layers[P.AIM]==0 and r.p.active(P.SOLO),"free refresh is not an order")
		for j in 4: r.refresh()
		var per_roll := 8 if elite else 4
		check(r.p.layers[P.AIM]==3*per_roll and r.uses[73]==3,"paid order respects its cap")
		r.dispatch(73,P.AIM)
		check(not r.config.has(73),"cancel the standing instruction after the last use")
		r.dispatch(73,P.AIM)
		r.refresh()
		check(r.p.layers[P.AIM]==3*per_roll and r.uses[73]==3,"reassigning does not buy a fourth proc")
		r.leave()
		r.enter()
		r.refresh()
		check(r.p.layers[P.AIM]==4*per_roll and r.uses[73]==1,"new dock keeps Joint Order and resets its allowance")
		r.exchange(1,9)
		r.refresh()
		check(r.config.get(73)==P.AIM and r.uses[73]==1,"an inactive target pauses without spending a use")
		r.exchange(1,9)
		r.refresh()
		check(r.p.layers[P.AIM]==5*per_roll and r.uses[73]==2,"reactivated order resumes automatically")
		r.exchange(1,9)
		r.dispatch(73,P.AIM)
		check(not r.config.has(73),"even a suspended order can be cancelled")
		r = build({0:1,1:85,2:19,3:92,4:46,5:73,7:75},elite)
		r.config[73] = P.HEAT
		r.refresh()
		check(r.p.advanced(P.HEAT) and not r.p.layers[P.HEAT],"one honor seat, no directed major")
		r.exchange(5,6)
		r.config[73] = P.HEAT
		r.refresh()
		check(not r.p.layers[P.HEAT],"major not selectable in the core either")
		r.slots[5] = r.card(57)
		r.rebuild()
		check(r.p.advanced(P.HEAT),"a five-piece major gains one honorary seat")
		r.exchange(4,9)
		check(not r.p.advanced(P.HEAT),"two seats cannot promote a four-piece major")
	for elite: bool in [false,true]:
		r = build({8:22,9:22})
		r.settle()
		check(r.p.layers[P.SHARE]==0 and r.p.layers[P.PAY]==0,"22 requires different cargo models")
		r = build({8:22,9:7,10:143})
		r.slots[8].elite = elite
		r.rebuild()
		r.settle()
		var layers := 8 if elite else 4
		check(r.p.layers[P.SHARE]==layers and r.p.layers[P.PAY]==0 and r.gains[22]==layers,"three distinct cargo models bank Research")
		check(r.p.pieces[P.SHARE]==1 and r.p.pieces[P.PAY]==1 and not r.p.active(P.SHARE),"22 cargo counts once for research")
		r.award(22)
		check(r.p.layers[P.SHARE]==layers and r.uses[22]==1,"22 triggers once")
	r = build({0:1,1:46,2:160,3:22,4:85})
	r.award(1)
	r.award(46)
	check(r.gains[1]==1 and r.gains[46]==4,"no Research gifts on direct awards")
	r = build({8:40,6:7,0:1,1:85})
	r.wave = 14
	r.enter()
	r.p.funds = 12
	r.pay(6)
	r.award(1)
	r.leave()
	var next := r.p.rng.randf()
	r.award(1)
	r.reset_battle()
	check(is_equal_approx(r.p.rng.randf(),next) and r.gains[1]==1,"rng and awards rollback")
	check(r.regroup() and r.uses[40]==1 and r.p.funds==7 and r.gains[1]==1,"regrouping preserves bills")

func bridges() -> void:
	var r := build({})
	check(r.cost==4 and r.p.funds==4,"first upgrade costs the entire first budget")
	r.leave()
	r.enter()
	check(r.cost==3 and r.p.funds==5,"second port offers upgrade with change")
	r.upgrade()
	check(r.tier==2 and r.p.funds==2 and r.price(0)<=2,"upgrade and still afford a first-rank item")
	r.buy(0)
	check(r.space()!=8 or not r.offers[0],"second port purchase after upgrading")
	r = build({0:1,1:85,2:19,3:46,4:92,5:73,6:75,7:114})
	check(r.p.active(P.SEAT) and r.p.advanced(P.HEAT) and r.p.active(P.RAM) and not r.p.active(P.FOLD),"honor enables a five plus two build, never one")
	check(r.p.pieces[P.RAM]==2 and r.p.count_for(P.RAM)==3 and r.p.required(P.RAM)==3 and r.p.required(P.HEAT,true)==6,"real badges unaffected")
	r.exchange(5,8)
	check(r.p.active(P.SEAT) and r.p.active(P.RAM) and r.p.advanced(P.HEAT),"honor always adds one to every major, even its own")
	r.exchange(6,9)
	check(not r.p.active(P.SEAT) and not r.p.advanced(P.HEAT) and not r.p.active(P.RAM) and r.p.required(P.RAM)==3,"stored honor cannot reduce thresholds")
	r = build({0:1,8:160,9:22,10:22,11:45,12:83,13:143})
	check(r.p.pieces[P.SHARE]==3 and r.p.active(P.SHARE) and r.p.active(P.PAY),"each distinct research cargo badge counts once")
	check(r.has(83) and not r.has(45) and r.has(22) and not r.p.active(P.VOLLEY),"83 works from cargo but 45 requires installation")
	r.award(1)
	r.award(1)
	check(r.p.layers[P.HEAT]==2 and not r.p.layers[P.SHARE],"no Research before departure")
	r.settle()
	check(r.p.layers[P.SHARE]==5 and r.p.layers[P.PAY]==1 and not r.uses.has(83),"Research includes active Dividend")
	r = build({0:2,1:108})
	check(r.p.active(P.WAVE) and not r.p.active(P.RAM),"two hulls bridge into tide independently")
	r = build({0:106,1:106,8:108})
	check(r.p.pieces[P.WAVE]==1,"duplicate and stored combat cards never grant extra bridges")

func clearance() -> void:
	var r := build({0:70,1:1,2:3,8:55})
	r.strategy = Run.Strategy.REMOTE
	check(r.use_strategy([0,2]),"link a second clearance recipient")
	var english := L.english
	for lang: bool in [false,true]:
		L.english = lang
		r.p.layers[P.HEAT] = 0
		var line: String = Forecast.sale(r,8)[1]
		var heat := L.t(P.NAMES[P.HEAT])
		var time := L.t(P.NAMES[P.TIME])
		check(heat+" +7" in line and time+" +7" in line,"clearance lists the actual amount per pact")
		r.p.layers[P.HEAT] = P.LAYER_CAP
		line = Forecast.sale(r,8)[1]
		check(heat not in line and time+" +7" in line,"a full first badge cannot claim the second badge's gain")
	L.english = english
	check(r.at(8)==55 and not r.gains.has(70),"hovering never spends the sale")
	r.p.layers[P.HEAT] = P.LAYER_CAP-2
	var sale := r.sell(8)
	check(r.p.layers[P.HEAT]==P.LAYER_CAP and r.p.layers[P.TIME]==7 and r.gains[70]==9,"actual sale respects each cap")
	check(sale.clearance=={P.HEAT:2,P.TIME:7} and sale.clearance_slots==[1,2],"each grant points back to the correct berth")
	r = build({0:70,1:1,2:85,8:55})
	r.strategy = Run.Strategy.REMOTE
	check(r.use_strategy([0,2]),"link two partners of the same pact")
	sale = r.sell(8)
	check(sale.clearance=={P.HEAT:7} and sale.clearance_slots==[1],"a shared major pays once at the local partner")
	r = build({0:70,1:55,2:77,8:131})
	r.slots[8].born = r.wave
	sale = r.sell(8)
	check(sale.clearance=={P.ETCH:7} and r.p.layers[P.ETCH]==11,"a second sale trigger cannot inflate the clearance line")

func replay_supply() -> void:
	var r := Run.new()
	r.set_bans([1,2,3,6,9,11,16])
	check(not r.choose_strategy(Run.Strategy.RETEST) and not r.strategy and r.choose_strategy(Run.Strategy.SALVAGE),
			"zero replay targets disallow Retest but a restricted specialization remains a manual choice")
	r.enter()
	r.tier = 2
	var old := r.offers.duplicate()
	var stock: int = r.pool[123]
	r.replace_offer(0,123)
	r.reward(123)
	check(r.offers==old and r.pool[123]==stock and not r.at(8) and not r._discoverable(123)
			and 123 not in r.eligible_cards(2,[],[],true) and 123 not in r.faction_stock(P.PAY)[1],
			"shop, targeted shelf, discovery and rewards all omit a stranded film")
	r.slots[0] = r.card(123)
	r.rebuild()
	check(r.has(123) and r.belongs(0,P.PAY) and 0 not in r.recast_targets(),"legacy film retains both badges without minting new copies")
	r = Run.new()
	r.set_bans([1,2,3,6,9,10,11])
	r.pool[145] = 0
	check(r.choose_strategy(Run.Strategy.RETEST) and Run.Stock.replay_targets(r.bans)==[145]
			and Forecast.replay_list(r).contains(L.module_text(145,"name")),"one sold-out model still permits Retest")
	r.enter()
	check(r._discoverable(123) and 123 in r.eligible_cards(2),"film allowed before reaching tier two")
	r.leave()
	r.enter()
	r.slots[8] = r.card(145)
	r.rebuild()
	var funds := r.p.funds
	check(r.use_strategy([8]) and r.p.layers[P.SHARE]==4 and r.p.funds==funds-1 and not r.use_strategy([8]),
			"one credit, once, cargo allowed on even dock")

func _ready() -> void:
	replay_supply()
	bridges()
	star_chart()
	consumable_sources()
	distribution()
	pools()
	no_passive_growth()
	clearance()
	for elite: bool in [false,true]: economy(elite)
	docking()
	finish_suite()
