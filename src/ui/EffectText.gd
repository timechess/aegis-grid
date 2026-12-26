extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")

# Common typography for the dock, handbook, training and archive.
# Live forecasts also pass through here, so the cache must not retain a
# different balance or layer count for every visit to the dock.
const P := preload("res://src/build/Pacts.gd")
const FONT := preload("res://assets/fonts/Dock.otf")
# Six fleets, then the independent guilds, in Pacts.NAMES order.
const ACCENT := ["ff8266","7cbcff","ffda81","c19bff","ffac61","63e3e6","8ddfcb","efad86","b9dc8a","ff9276","94ddff","9eb9ff","8dddc2","efca84","7acfc7","f1b79c","c0b4ef","eba5d6"]

# Shared between the inspector, discoveries and the archive.
# Keep measurements, faction names and short action terms on one line. A
# short last line is more expensive than a break at a clause boundary.
const PHRASES := [
	Msg.effect_text_cease_fire, Msg.effect_text_idle_time, Msg.effect_text_max_heat,
	Msg.effect_text_partner, Msg.effect_text_active, Msg.effect_text_add, Msg.dock_badge,
	Msg.effect_text_after_use, Msg.effect_text_unlock, Msg.effect_text_count, Msg.effect_text_spend,
	Msg.effect_text_waive, Msg.effect_text_regen_delay, Msg.effect_text_use, Msg.effect_text_heat_gain,
	Msg.effect_text_extend, Msg.effect_text_wait, Msg.effect_text_extra, Lex.ZH.instrument.shift,
	Msg.effect_text_energy, Msg.effect_text_heat_lock, Msg.effect_text_overload, Msg.pilot_flow_trail_burst,
	Msg.effect_text_damage, Msg.effect_text_bonus_damage, Msg.practice_readout_dot,
	Msg.build_panel_max_armor, Msg.effect_text_regen, Msg.effect_text_normal_drift,
	Msg.pilot_flow_perfect_drift, Msg.effect_text_same_ship, Msg.effect_text_below, Msg.effect_text_short,
	Msg.effect_text_per_second, Msg.effect_text_up_to, Msg.effect_text_at_least, Msg.effect_text_each,
	Msg.effect_text_current, Msg.practice_readout_side, Msg.effect_text_crit, Msg.training_desk_armor,
	Msg.effect_text_energy_2, Msg.effect_text_flames, Msg.pilot_flow_relaunch, Msg.effect_text_relaunch,
	Msg.pilot_flow_precision_ram, Msg.effect_text_relaunch_2, Msg.effect_text_star, Msg.effect_text_range,
	Msg.effect_text_mark, Msg.effect_text_active_2, Msg.effect_text_bullet, Msg.build_panel_gun_damage,
	Msg.build_panel_max_heat, Msg.build_panel_max_shields, Msg.effect_text_engine, Msg.effect_text_shield,
	Msg.effect_text_core, Msg.effect_text_weapon, Msg.practice_readout_fire, Msg.effect_text_hit,
	Msg.effect_text_gain, Msg.effect_text_trigger, Msg.effect_text_overdrive, Msg.effect_text_overload_2,
	Msg.effect_text_mark_2, Msg.effect_text_enemy, Msg.campaign_text_damage, Msg.practice_readout_trail,
	Msg.effect_text_dash, Msg.pilot_flow_ram, Msg.practice_readout_ram, Msg.effect_text_restore,
	Msg.pilot_flow_shields, Msg.pilot_flow_fuel, Msg.effect_text_extra_2, Msg.effect_text_wrap,
	Msg.flight_style_drift, Msg.effect_text_ignition, Msg.effect_text_beam, Msg.effect_text_credits,
	Msg.dock_forecast_free_reroll, Msg.dock_rerolls, Msg.effect_text_reroll, Msg.effect_text_dock,
	Msg.effect_text_launch, Msg.effect_text_fit, Msg.squad_art_modules, Msg.effect_text_same_pair,
	Msg.faction_core, Msg.faction_allied, Msg.effect_text_same, Msg.effect_text_target,
	Msg.effect_text_total, Msg.effect_text_duration, Msg.campaign_text_pattern, Msg.campaign_text_pattern_2,
	Msg.effect_text_release, Msg.relay_console_transmit, Msg.pilot_flow_heat, Msg.effect_text_first,
	Msg.effect_text_discovery, Msg.build_panel_elite, Msg.standard, Msg.effect_text_first_2,
	Msg.effect_text_cool,
]
const MAX_LAYOUTS := 4096
const MAX_TOKENS := 2048
static var text_cache: Dictionary[String,PackedStringArray] = {}
static var token_cache: Dictionary[String,PackedStringArray] = {}
static var _phrases := _index_phrases()

static func _index_phrases() -> Dictionary:
	var index := {}
	for group: Array in [P.NAMES,PHRASES]:
		for term: String in group:
			index.get_or_add(term[0],[]).append(term)
	return index

static func _remember(cache: Dictionary,key: String,value: PackedStringArray,limit: int) -> PackedStringArray:
	# Dictionaries preserve insertion order. Read just the oldest key,
	# then erase outside the loop without copying the whole key set.
	if cache.size()>=limit:
		var oldest := ""
		for entry: String in cache:
			oldest = entry
			break
		cache.erase(oldest)
	cache[key] = value
	return value

static func text_width(s: String,sz: int) -> float:
	return FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x

static func words(body: String) -> PackedStringArray:
	var pos := 0
	var tokens := PackedStringArray()
	if L.english:
		for word in body.split(" ",false):
			tokens.append((" " if tokens.size() else "")+word)
		return tokens
	while pos<body.length():
		var begin := pos
		# Keep opening marks, signs and multipliers with their operand.
		while pos<body.length() and body[pos] in " （“+×": pos += 1
		if pos>=body.length():
			if begin<pos: tokens.append(body.substr(begin))
			break
		var quote_end := body.find("」",pos) if body[pos]=="「" else -1
		if quote_end>=0 and quote_end-pos<10:
			pos = quote_end+1
		elif body[pos] in "0123456789":
			while pos<body.length() and body[pos] in "0123456789.%": pos += 1
			var unit := pos+1 if body.substr(pos,1)==" " else pos
			if body.substr(unit,3)=="点/秒": pos = unit+3
			elif unit<body.length() and body[unit] in "次秒层枚件款发颗个艘道种倍点组段": pos = unit+1
		else:
			var length := 1
			for term: String in _phrases.get(body[pos],[]):
				if body.substr(pos,term.length())==term:
					length = term.length()
					break
			pos += length
		while pos<body.length() and body[pos] in "，。、！？）；：”」": pos += 1
		tokens.append(body.substr(begin,pos-begin))
	return tokens

static func effect_lines(body: String,w: float,sz: int,exact := false) -> PackedStringArray:
	body = L.t(body)
	if "\n" in body:
		var paragraphs := PackedStringArray()
		for line in body.split("\n",false): paragraphs.append_array(effect_lines(line,w,sz,exact))
		return paragraphs
	body = body.strip_edges()
	if w<=0: return PackedStringArray([body])
	var locale := "/en/" if L.english else "/zh/"
	var key := str(sz,"/",w,locale,body)
	var cached: Variant = text_cache.get(key)
	if cached is PackedStringArray: return cached
	if text_width(body,sz)<=w:
		return _remember(text_cache,key,PackedStringArray([body]),MAX_LAYOUTS)
	var content := locale+body
	if not token_cache.has(content): _remember(token_cache,content,words(body),MAX_TOKENS)
	var tokens := token_cache[content]
	var total := tokens.size()
	# Shape individual terms once. Verify the actual final lines below so
	# kerning never clips a word or causes a hidden line on a narrow card.
	var widths := PackedFloat32Array()
	var first := PackedFloat32Array()
	for item in tokens:
		var advance := text_width(item,sz)
		widths.append(advance)
		first.append(text_width(item.strip_edges(),sz) if item.begins_with(" ") else advance)
	var best := PackedFloat64Array()
	var stop := PackedInt32Array()
	best.resize(total+1)
	stop.resize(total)
	for i in range(total-1,-1,-1):
		var used := 0.0
		best[i] = INF
		for j in range(i,total):
			used += first[j] if i==j else widths[j]
			if exact: used = text_width("".join(tokens.slice(i,j+1)).strip_edges(),sz)
			if j>i and used>w: break
			var slack := 1.0-used/w
			var cost := best[j+1]+4.0+2.4*slack*slack
			if j+1<total:
				if tokens[j][-1] in "，。；：": cost -= 0.46
				elif tokens[j+1].strip_edges().begins_with("（"): cost -= 0.25
				elif tokens[j][-1] in "不未" or tokens[j].strip_edges() in ["（最多",Msg.effect_text_up_to,Msg.effect_text_at_least,Msg.effect_text_extra_2,Msg.effect_text_per_second,Msg.effect_text_use,"本次"]: cost += 0.65
				elif tokens[j][-1] in "第为每于与在的和将该本仅使或有从按至可对": cost += 0.72
				if tokens[j+1].strip_edges().left(1) in "，。的时后前内中和或倍次": cost += 0.64
			if cost<best[i]:
				best[i] = cost
				stop[i] = j+1
	var lines := PackedStringArray()
	var start := 0
	while start<total:
		var end := stop[start]
		var line := "".join(tokens.slice(start,end)).strip_edges()
		if not exact and text_width(line,sz)>w: return effect_lines(body,w,sz,true)
		lines.append(line)
		start = end
	return _remember(text_cache,key,lines,MAX_LAYOUTS)

# Work from the measured, wrapped line. Prefix widths keep the underlying
# layout unchanged when an amount is printed in a second colour.
static func amounts(canvas: Control,at: Vector2,body: String,sz: int,text: Color,accent: Color) -> void:
	var i := 0
	while i<body.length():
		var start := i
		var numeric := body[i] in "0123456789"
		var close := body.find("」",i) if body[i]=="「" else -1
		if close>=0:
			numeric = true
			i = close+1
		elif numeric:
			while i<body.length() and body[i] in "0123456789.%": i += 1
		else:
			i += 1
			while i<body.length() and body[i] not in "0123456789「": i += 1
		var p := at+Vector2(text_width(body.left(start),sz),0)
		canvas.draw_string(FONT,p,body.substr(start,i-start),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,accent if numeric else text)

# Only label exceptions to normal fitting. Instant goods never enter the hold.
static func usage(d: Dictionary, compact := false) -> String:
	if d.get("stored",false): return L.msg("effect_text_use_from_cargo")
	if d.get("instant",false): return L.t(Msg.dock_instant if compact else Msg.effect_text_instant_use)
	if d.cargo: return L.t(Msg.dock_run_cargo if compact else Msg.build_panel_works_in_cargo)
	return ""

static func copy_rule(d: Dictionary) -> String:
	if d.get("stored",false): return L.msg("dock_forecast_consumables_without_an_elite_effect_cannot")
	if d.get("instant",false): return L.msg("effect_text_each_purchase_resolves_immediately_once_per")
	if d.get("when","")=="obtain": return L.msg("effect_text_triggers_on_every_pickup_slot_swaps")
	return L.msg("effect_text_one_copy_works_fitted_beats_cargo")

static func limits(d: Dictionary, actual := -1,elite := false) -> String:
	var cap: int = d.get("elite_cap",d.cap) if elite else d.cap
	if actual>=0: cap = actual
	if d.get("on_triple",false): return L.msg("effect_text_consumes_one_copy_per_triple")
	if d.get("consume",false): return L.t(Msg.dock_single_use if d.get("instant",false) or d.get("stored",false) else Msg.effect_text_copy_per_dock)
	if d.get("when","")=="obtain": return L.msg("effect_text_once_per_pickup")
	if d.get("hybrid",false): return L.msg("effect_text_shared_uses")%cap
	if d.has("relay"): return L.msg("effect_text_affects_the_paired_slot_only")
	var timer := ""
	if d.cd:
		var label := L.msg("effect_text_cooldown_per_target") if d.get("per_target_cd",false) else L.msg("effect_text_cooldown")
		timer = label+String.num((d.get("elite_cd",d.cd) if elite else d.cd)/60.0,2).trim_suffix(".0")+L.msg("effect_text_s")
	if d.has("target"):
		if not cap: return L.msg("effect_text_every_trigger_counts")
		if d.has("when"): return L.msg("effect_text_up_to_per_dock")%cap
		if timer: return L.msg("effect_text_per_wave")%cap+"  "+timer
		return L.msg("effect_text_up_to_per_wave")%cap
	if d.kind in [Msg.modules_trade,Msg.modules_utility] and cap: return L.msg("effect_text_uses_per_model_per_dock")%cap
	return timer

# Explanations are opt-in. Match the live description so the handbook,
# in-port dossier and issued badges never require a separate ID list.
const TERMS := {
	Msg.pilot_flow_perfect_drift:Msg.effect_text_enter_at_speed_turn_aim_and,
	Msg.effect_text_relaunch_2:Msg.effect_text_vanguard_ram_with_shields_aim_and,
	Msg.effect_text_boost:Msg.effect_text_hold_dash_to_keep_thrusting_until,
	Msg.effect_text_ram_chain:Msg.effect_text_vanguard_rams_within_s_relaunch_for,
	Msg.effect_text_break:Msg.effect_text_your_ship_s_own_shields_fall,
	Msg.duel_graze:Msg.effect_text_pass_a_bullet_above_speed_without,
	Msg.effect_text_block:Msg.effect_text_shielded_dash_vanguard_guards_the_front,
	Msg.effect_text_overshield:Msg.effect_text_a_temporary_barrier_that_absorbs_hits,
	Msg.effect_text_partner:Msg.effect_text_usually_the_active_module_in_the,
	Msg.dock_former_partner:Msg.effect_text_your_partner_from_last_wave_must,
	Msg.effect_text_high_heat:Msg.effect_text_at_least_heat_below_maximum_and,
	Msg.modules_stacks:Msg.effect_text_adds_faction_stacks_stored_stacks_survive,
	Msg.effect_text_direct:Msg.effect_text_a_direct_hit_from_a_main,
	Msg.effect_text_hull:Msg.effect_text_a_ship_s_main_hull_usually,
	Msg.effect_text_mark_2:Msg.effect_text_etch_deals_damage_over_time_base,
	Msg.effect_text_overdrive:Msg.effect_text_press_overdrive_at_full_charge_below,
	Msg.effect_text_overload_2:Msg.effect_text_redline_reaches_maximum_gun_damage_and,
	Msg.effect_text_max_heat:Msg.effect_text_at_maximum_heat_advanced_redline_can,
	Msg.effect_text_heat_lock:Msg.effect_text_the_gun_pauses_while_it_cools,
	Msg.effect_text_bullet:Msg.effect_text_an_enemy_projectile_your_trail_can,
	Msg.effect_text_vulnerable:Msg.effect_text_takes_more_damage_reapplying_only_refreshes,
	Msg.effect_text_interrupt:Msg.effect_text_interrupt_an_enemy_attack_by_meeting,
	Msg.pilot_flow_precision_ram:Msg.effect_text_vanguard_dash_with_shields_and_ram,
	Msg.effect_text_durability:Msg.effect_text_hits_and_blocks_drain_a_trail,
	Msg.effect_text_fuel_debt:Msg.effect_text_borrow_up_to_fuel_to_dash,
	Msg.effect_text_new_group:Msg.effect_text_the_next_group_spawns_in_the,
	Msg.faction_core:Msg.effect_text_redline_vanguard_chronos_etch_comet_and,
	Msg.faction_allied:Msg.effect_text_badges_outside_the_six_core_factions,
	Msg.faction_allied_combat:Msg.effect_text_focus_volley_carapace_ember_coolant_longburn,
	Msg.effect_text_combat_faction:Msg.effect_text_all_six_core_factions_plus_focus,
	Msg.dock_rerolls:Msg.effect_text_press_roll_to_reroll_use_free,
	Msg.effect_text_paid_roll:Msg.effect_text_spend_credit_to_reroll_the_shop,
	Msg.dock_forecast_free_reroll:Msg.effect_text_rolls_stack_dock_only_rolls_expire,
	Msg.dock_badge:Msg.effect_text_add_a_badge_all_original_factions,
	Msg.effect_text_this_dock:Msg.effect_text_from_arrival_until_launch,
	Msg.effect_text_ignition:Msg.effect_text_the_instant_you_press_dash_to,
	Msg.practice_readout_side:Msg.effect_text_fires_alongside_the_gun_for_of,
	Msg.effect_text_base_ram:Msg.effect_text_ram_damage_before_chains_precision_and,
	Msg.effect_text_shielded:Msg.effect_text_your_ship_has_shields_remaining,
	Msg.effect_text_triple:Msg.effect_text_standard_copies_merge_into_an_elite,
	Msg.build_panel_elite:Msg.effect_text_standard_copies_merge_and_trigger_a,
	Msg.effect_text_discovery:Msg.effect_text_pick_a_free_reward_one_tier
}

static func terms(d: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	var body: String = d.normal+d.elite+d.note
	for term: String in TERMS:
		if term==Msg.build_panel_elite and (term not in d.normal or Msg.effect_text_triple in body): continue
		if term==Msg.faction_allied and Msg.faction_allied_combat in body: continue
		if term==Msg.effect_text_partner and Msg.dock_former_partner in body: continue
		if term in body or (term==Msg.modules_stacks and d.kind==Msg.modules_stacks): result.append(term)
	return result

static func rule_text(id: int) -> String:
	var d: Dictionary = L.DATA[id]
	var text := L.module_text(id,"note")
	if d.kind in [Msg.modules_trade,Msg.modules_utility] or d.get("when","") in ["refresh","sale"]:
		text += " "+copy_rule(d)
	return text
