extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("FlightText.gd")
const Field := preload("res://src/combat/Sector.gd")
const ClockBoss := preload("res://src/enemies/bosses/LastHour.gd")

# A boss chooses the current tell. Only the display formats clocks and captions.
static func boss_hint(boss: Field.Boss) -> String:
	var key := boss.hint()
	match key:
		Field.Boss.STUN_HINT: return L.t(key)%(boss.stun/60.0)
		ClockBoss.MIRROR_HINT: return L.t(key)+L.t(boss.advice)
		ClockBoss.BELL_HINT: return L.t(key)%(boss as ClockBoss).toll+L.t(boss.advice)
	return L.t(key)

const Drills := preload("res://src/training/DrillBook.gd")

static func describe(field: Field) -> String:
	if field.boss: return boss_hint(field.boss)
	if field.waves.size() and not field.waves[0].is_empty() and field.waves[0][0] in Field.Stats.DRILLS:
		return Drills.description("".join(field.waves))
	if field.intro>0:
		var names := PackedStringArray()
		for k in field.waves[field.wave]: names.append(L.t(Field.Stats.caption(k)))
		return "    ·    ".join(names)
	for z in field.zones:
		if z.spent or z.expired() or z.age>=z.windup+z.duration: continue
		match z.tag:
			"wire": return Msg.combat_hints_break_either_end_of_the_mine
			"seam": return Msg.combat_hints_leave_the_rift_or_kill_the
			"recoil": return Msg.combat_hints_pass_through_the_cyan_gap_behind
			"pincer": return Msg.combat_hints_turn_away_from_the_closing_pincers
			"glass": return Msg.combat_hints_shatter_the_lens_to_stop_the
			"tide": return Msg.combat_hints_cut_back_through_the_cyan_gap
			"needle": return Msg.combat_hints_cross_the_beam_after_it_locks
			"choir": return Msg.combat_hints_destroy_the_buoy_to_stop_the
	for b in field.active:
		if b.seeking: return Msg.combat_hints_block_the_seekers_with_your_trail
	var alive := {}
	for u in field.units:
		if u.jump>0: return Msg.combat_hints_stand_on_the_beacon_to_block
		if u.k=="V" and u.alarm>0: return Msg.combat_hints_race_through_the_gold_ring_to
		if u.k=="knot": return Msg.combat_hints_break_two_nodes_to_cut_the
		if u.k=="mote": return Msg.combat_hints_destroy_the_magazines_around_the_shell
		if u.hp>0: alive[u.k] = int(alive.get(u.k,0))+1
	if alive.get("C",0)>1: return Msg.combat_hints_cluster_the_chargers_and_kill_one
	if alive.has("H"): return Msg.combat_hints_hit_the_tender_three_times_or
	if alive.has("M") and alive.has("pod"): return Msg.combat_hints_break_the_mine_pod_then_destroy
	if alive.has("B"): return Msg.combat_hints_flank_the_shield_or_bait_a
	if alive.has("L"): return Msg.combat_hints_destroy_the_plasma_orb_to_stop
	if alive.has("g"): return Msg.combat_hints_pass_through_the_cyan_gap_in
	if alive.has("T"): return Msg.combat_hints_heat_rings_raise_your_gun_heat
	return Msg.combat_hints_clear_the_group
