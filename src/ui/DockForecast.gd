extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Mod := preload("res://src/build/ModuleRules.gd")
const D := Run.DATA
const Ship := preload("res://src/flight/FlightModel.gd")

# A private transaction for the particular command under the pointer. No
# voyage, persistence, live card dictionaries or stock RNG are shared.
static func preview(r: Run) -> Run:
	var q := Run.new()
	r.copy_port_to(q)
	return q

static func departure(r: Run) -> Run:
	var q := preview(r)
	q.settle()
	return q

static func yard(q: Run) -> String:
	if q.yard_target<0: return L.msg("dock_forecast_no_active_core_faction")
	if not q.yard_layers: return L.msg("dock_forecast_no_spare_credits_or_at_cap")
	var used := int(q.events.payments.get(118,0))
	return L.fmt(Msg.dock_forecast_use,[used,P.NAMES[q.yard_target],q.yard_layers])

static func lost_badges(r: Run,i: int) -> String:
	var names := PackedStringArray()
	for t: int in r.slots[i].get("added",[]): names.append(L.t(P.NAMES[t]))
	return "" if names.is_empty() else L.msg("dock_forecast_lost")+L.list(names)

static func rank_name(p: P,t: int) -> String:
	return L.msg("training_desk_upgraded") if p.advanced(t) else (L.msg("training_desk_active") if p.active(t) else L.msg("dock_forecast_off"))

static func pact_changes(r: Run,q: Run) -> String:
	var changes := PackedStringArray()
	for t in P.NAMES.size():
		var rank := rank_name(q.p,t)
		var changed := rank!=rank_name(r.p,t)
		if not changed and r.p.count_for(t)==q.p.count_for(t): continue
		var line := L.t(P.NAMES[t])
		if r.p.count_for(t)!=q.p.count_for(t): line += "  %d → %d"%[r.p.count_for(t),q.p.count_for(t)]
		if changed: line += "  "+rank
		changes.append(line)
	return "    ".join(changes)

static func transfer(r: Run,t: int,i: int) -> Array:
	var q := preview(r)
	q.add_badge(i,t)

	return [L.t(D[r.at(i)].name)+"    +    "+L.t(P.NAMES[t]),pact_changes(r,q),""]

static func exchange(r: Run,i: int) -> Array:
	var n := r.at(i)
	var rank := mini(6,D[n].tier+1)
	var count := mini(r.trade_candidates(i).size(),r.quality(59))
	return [L.t(D[n].name),L.msg("dock_forecast_tier_options")%[L.ROMAN[D[n].tier],L.ROMAN[rank],count],lost_badges(r,i)]

static func order(r: Run,n: int,j: int) -> Array:
	var q := preview(r)
	var id := r.offers[j] if n==21 else r.at(j)
	var title := L.t(D[id].name)
	if n==21:
		if j not in q.keep: q.toggle_mark(j)
		q._return_stock(true)
		return [title,L.msg("dock_forecast_price")%[r.price(j),q.price(j)],L.msg("dock_forecast_held")%[q.receipts.size(),r.quality(21)]]
	if not Run.Catalog.has_elite(Run.DATA[id]): return [title,L.msg("dock_forecast_consumables_without_an_elite_effect_cannot"),L.msg("dock_forecast_gain_a_standard_copy")]
	var triple := r.triple_parts(id).size()>=2
	var supply := L.msg("dock_forecast_tier_discovery")%L.ROMAN[mini(6,r.tier+1)] if triple else L.msg("dock_forecast_standard")%(r.normals(id).size()+1)
	return [title,supply,L.msg("dock_forecast_gain_a_standard_copy")]

static func option(r: Run,n: int,key: String,j: int,offer: int) -> Array:
	if key=="transfer": return transfer(r,r.slots[offer].badge,j)
	if key=="recast": return order(r,28,j)
	if key=="trade": return exchange(r,j)
	if n==18:
		return [L.t(Msg.dock_former_partner if j else P.NAMES[P.REPAIR]),L.msg("dock_forecast_sell_a_module_from_last_wave"),L.msg("dock_forecast_stacks_each")%(6 if r.quality(18)==2 else 3) if j else L.msg("dock_forecast_pattern")%r.stack_value(n)]
	if n==137 and j<0:
		return [L.t(P.NAMES[P.VOLLEY]),L.msg("dock_forecast_same_tier_pair"),L.msg("dock_forecast_pattern")%r.stack_value(n)]
	if n==137:
		var tags := r.actions.active_tags(j).filter(func(t: int) -> bool: return t>=6)
		var words := PackedStringArray()
		for t: int in tags: words.append(L.t(P.NAMES[t]))
		var amount := 6 if r.quality(n)==2 else 3
		return [L.t(D[r.at(j)].name),L.list(words),L.msg("dock_forecast_stacks_each")%amount if words.size()>1 else L.msg("dock_forecast_pattern")%amount]
	if n==73:
		var title := L.t(P.NAMES[j])
		if not r.p.active(j): return [title,L.msg("training_desk_inactive"),""]
		if not r.eligible_economy(73): return [title,L.msg("dock_forecast_next_dock"),""]
		var q := preview(r)
		q.config[73] = j
		q.award(73)
		return [title,L.msg("dock_forecast_paid_reroll_stacks")%[r.p.layers[j],q.p.layers[j]],L.msg("dock_left_this_dock")%(D[73].cap-int(r.uses.get(73,0)))]
	return order(r,n,j)

static func sale(r: Run,i: int) -> Array:
	var sources := r.sale_sources(i)
	var items := [L.msg("dock_forecast_price_2")%r.resale(i)]
	for n: int in sources: items.append(L.fmt("%s +%d",[L.t(D[n].name),sources[n]]))
	var t := r.stack_target(70)
	var q := preview(r)
	q.sell(i)
	var award := int(q.gains.get(70,0))-int(r.gains.get(70,0))
	var result := L.fmt(Msg.dock_forecast_clearance,[L.t(P.NAMES[t]),award]) if award>0 else L.msg("dock_forecast_after_sale")%q.p.funds
	return ["    ".join(items),result,pact_changes(r,q)]

static func economy(r: Run,n: int) -> String:
	if n==7:
		if not r.eligible_economy(7): return L.msg("dock_forecast_no_free_rolls_left_here")
		return L.msg("dock_forecast_paid_rolls_to_next_free_roll")%(3-r.quality(7)-int(r.progress.get("7:",0)))
	if n==8:
		if r.wave>=15: return L.msg("dock_forecast_final_dock")
		return L.msg("dock_forecast_next_dock_2")%r.quality(8) if r.has(8) and r.full(2) else L.msg("dock_forecast_fill_both_shield_slots_before_launch")
	if n==40:
		return L.msg("dock_forecast_spend_more_for_back")%[6-int(r.progress.get("ledger",0)),r.quality(40)] if r.eligible_economy(40) else L.msg("dock_forecast_refund_cap_reached")
	if n==50:
		return L.msg("dock_forecast_saved_discounts_left")%[r.progress.get("50:saved",0),maxi(0,2-int(r.uses.get(50,0)))]
	if n in [14,26]: return L.msg("dock_left_this_dock")%r.triggers_left(n)
	return ""

static func target_name(r: Run,n: int) -> String:
	if n==21: return L.msg("dock_forecast_held_2")%r.keep.size() if r.keep.size() else ""
	var pick: int = r.config.get(n,-1)
	if n==18: return L.t(Msg.dock_former_partner if pick==1 else Msg.faction_stats_carapace)
	if n==137 and pick<0: return L.msg("faction_stats_volley")
	if pick<0: return ""
	if n==137: return L.t(D[r.at(pick)].name) if r.at(pick) else ""
	return L.t(P.NAMES[pick]) if pick<P.NAMES.size() else ""

static func dispatch_status(r: Run,n: int) -> String:
	var target := target_name(r,n)
	if not r.eligible_economy(n):
		if n==73 and r.can_assign(n): return L.msg("dock_forecast_next_dock_3")%(target if target else L.msg("dock_forecast_choose"))
		return L.msg("dock_used_up_here")
	if target.is_empty():
		var count := r.dispatch_targets(n).size()
		if not count:
			match n:
				21: return L.msg("dock_forecast_no_stock")
				28: return L.msg("dock_no_standard_module_to_copy")
				59:
					for i in range(8,18):
						if r.trade_input(i): return L.msg("dock_forecast_no_same_faction_stock")
					return L.msg("dock_forecast_no_other_standard_cargo")
				73: return L.msg("dock_forecast_activate_a_stackable_allied_faction")
				82: return L.msg("dock_forecast_activate_a_faction")
				137: return L.msg("dock_forecast_requires_partners_of_equal_tier")
				152: return L.msg("dock_forecast_activate_a_combat_ally")
		if n in [73,82,152]: return L.msg("dock_forecast_factions")%count
		return (L.msg("dock_forecast_offers_to_hold") if n==21 else L.msg("dock_forecast_sources"))%count
	if n==137 and r.config.has(n) and r.config[n] not in r.dispatch_targets(n): return target+"    ·    "+L.msg("dock_forecast_requirements_unmet")
	if n in [73,82,152]:
		if not r.p.active(r.config[n]): return target+"    ·    "+L.msg("training_desk_inactive")
	return target

static func roll_hint(r: Run) -> String:
	var parts := [L.msg("dock_forecast_free_reroll")+" ×%d"%r.p.free if r.p.free else L.msg("dock_forecast_roll_costs")]
	if r.events.get("supply_roll",false): parts.append(L.msg("dock_forecast_expires_on_departure"))
	if r.keep.size(): parts.append(target_name(r,21))
	if r.config.is_empty() and r.orders.is_empty(): return "    ·    ".join(parts)
	# A paid roll grants stacks before held goods are redeemed. Returning stock
	# can free the last copy, and earlier reservations take shelf space first.
	var q := preview(r)
	if not q.p.free and q.config.has(73):
		var t: int = q.config[73]
		q.award(73)
		var gain := q.p.layers[t]-r.p.layers[t]
		if gain>0: parts.append(target_name(r,73)+L.msg("dock_forecast_pattern")%gain)
	q._return_stock(true)
	var queue := q.stock_queue()
	if queue.size()==1: parts.append(L.msg("dock_order")+"  "+L.t(D[queue[0]].name))
	elif queue.size()>1: parts.append(L.msg("dock_forecast_orders")%queue.size())
	return "    ·    ".join(parts)

static func spark_preview(r: Run,elite: bool) -> String:
	var gap := maxi(0,r.p.required(P.HEAT)-r.p.count_for(P.HEAT))
	var lanes := Mod.sparks(r.p.layers[P.HEAT],D[72].rank_values[int(elite)])
	# A purchase normally goes to cargo. Only an actual refit can tell us
	# which badge would be replaced on a full hull.
	if gap: return L.msg("dock_forecast_need_redline_sparks_on_activation")%[gap,lanes]
	return (L.msg("dock_forecast_per_overload_shot") if r.has(72) else L.msg("dock_forecast_if_fitted_per_shot"))+L.msg("dock_forecast_sparks")%lanes

static func mode(r: Run,n: int) -> String:
	if not r.has(n): return ""
	var elite := r.quality(n)==2
	if D[n].has("relay"):
		var id := r.at(r.partner(n))
		if not id: return L.msg("dock_forecast_fit_a_working_partner_in_the")
		if n==123:
			if D[id].get("when","")!="obtain": return L.msg("dock_forecast_partner_has_no_pickup_effect")
			return L.fmt(Msg.dock_forecast_dock_to_trigger,[D[id].name,r.quality(n)])
		if n==124:
			if not r.launch_growth(id): return L.msg("dock_forecast_partner_has_no_launch_effect")
			if not r.repeatable_launch(id): return L.msg("dock_forecast_partner_cannot_repeat_on_launch")
			return L.fmt(Msg.dock_forecast_repeat_at_launch,[D[id].name])
		if not r.bonus_triggers(id):
			return L.msg("dock_forecast_partner_earns_no_stacks_in_combat")
		return L.fmt(Msg.dock_forecast_trigger_limit,[D[id].name,D[id].cap,r.trigger_limit(id)])
	match n:
		31,101,164:
			if n==164 and not r.p.active(P.VOLLEY): return L.msg("forecast_volley")
			var target := Ship.ORGAN_AT if n==164 else Ship.ANNEAL_AT
			return L.msg("forecast_cooling")%[100*target/r.p.heat,100*Ship.VENT_AT/r.p.heat]
		87:
			return L.msg("forecast_return")%(r.p.trail*r.magnitude(87))
		151:
			if not r.p.active(P.FUEL): return L.msg("forecast_fuel")
			return L.msg("forecast_jet")%(r.p.base*r.magnitude(151))
		41:
			return L.msg("dock_forecast_extra_shots_after_drifting")%int(r.magnitude(41)) if r.effect_enabled(41) else L.msg("dock_forecast_fit_in_an_engine_slot")
		51:
			if not r.p.active(P.FOLD): return L.msg("dock_forecast_requires_prism")
			return L.msg("dock_forecast_prism_with_moonwell_deals_extra_damage")%(r.p.attached*(1.0+Mod.well_bonus(r.p,r.quality(51))))
		56:
			return L.msg("dock_forecast_overdrive_gun_rate")%[r.p.bridge_power()*100,r.p.bridge_rate()*100]
		72:
			return spark_preview(r,elite)
		128:
			if not r.p.active(P.HEAT): return L.msg("dock_forecast_requires_redline")
			return L.msg("dock_forecast_heat_capacity_peak_firepower_at")%[r.p.heat,r.p.heat*P.heat_threshold(2 if elite else 1)]
		129:
			if not r.p.active(P.FLAME): return L.msg("dock_forecast_requires_comet")
			return L.msg("dock_forecast_spent_jets_can_still_trigger_bursts")
		126:
			return L.msg("dock_forecast_laser_damage_of_gun_damage")%(Mod.lance(r.p,r.quality(126))*100)
	return ""

static func refit(r: Run,source: int,dest: int) -> String:
	if dest<0 or source==dest: return ""
	var q := preview(r)
	q.exchange(source,dest)
	return pact_changes(r,q)
