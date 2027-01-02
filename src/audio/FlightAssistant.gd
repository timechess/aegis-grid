extends "res://src/audio/AnnChannel.gd"

# Listen to committed presentation events. Never draw from the voyage RNG
# or change a decision, a clock, a network message or a save checkpoint.
const Run := preload("res://src/campaign/DockRun.gd")
const Voyage := Run.Voyage
const LOW_ARMOR := .25
const IDLE_DELAY := 20.
const IDLE_REST_MIN := 20.
const IDLE_REST_MAX := 30.
var flow: Control
var lab: Node
var heard_intro := false
var greeting_pending := false
var crew_handoff := false
var focused := true
var idle := 0.
var idle_rest := -1.
var idle_played := {}
var last_idle := ""
var departure_line := ""
var calls := {}
var hits: Array[Vector2] = []
var initial_count := 0
var kills := 0
var last_kill := -100.
var last_hit := -100.
var last_danger := -100.
var fired_at := -100.
var warn_until := -100.
var paying_heat := false
var paying_time := false
var was_locked := false
var stock := {}
var stock_until := 0.
var stock_at := -100.
var offer_slot := -1
var offer_id := 0
var critical := false
var boss_destroyed := false
var voyage_seen := false

func attach(owner_flow: Control) -> void:
	flow = owner_flow
	lab = flow.lab
	flow.bridge.assistant_chosen.connect(select_voice)
	flow.bridge.optics_online.connect(greet)
	flow.bridge.hidden.connect(_bridge_hidden)
	lab.audio.silenced.connect(_scene_audio_stopped)
	get_window().focus_exited.connect(_focus.bind(false))
	get_window().focus_entered.connect(_focus.bind(true))

func _scene_audio_stopped() -> void:
	# Restarting the arena clears its effects, even on a trip to the menu.
	# Only pending cues belong to that arena. The speaker belongs to the pilot.
	next = ""
	departure_line = ""
	if lab.exiting or (lab.audio.muted and audible_start): reset_channel()

func _focus(value: bool) -> void:
	focused = value
	# A permission dialog or window switch can interrupt a long line.
	if value:
		output.stream_paused = false
	elif _in_lobby() or _in_cockpit():
		if output.playing: output.stream_paused = true
	else:
		departure_line = ""
		reset_channel()

func _in_lobby() -> bool:
	return flow.coop.visible and not flow.coop.party and not lab.exiting

func _bridge_hidden() -> void:
	# The archive and records also cover the bridge. They share its clock.
	if lab.campaign!=null or not lab.menu: dismiss_idle()

func dismiss_idle() -> void:
	super.dismiss_idle()
	idle = 0.
	idle_rest = -1.

func select_voice(kind: bool, use_ash := false) -> void:
	enabled = true
	warm = kind
	recent.clear()
	heard_intro = false
	greeting_pending = false
	_use_voice(use_ash)

func switch_assistant(use_ash: bool) -> void:
	if not enabled or ash==use_ash: return
	# Preserve the pilot's personality choice, combat cooldowns and post-speech gap.
	_use_voice(use_ash)
	greeting_pending = _in_cockpit()

func _use_voice(use_ash: bool) -> void:
	reset_channel()
	ash = use_ash
	last_was_idle = false
	last.clear()
	idle_played.clear()
	last_idle = ""
	idle_rest = -1.
	idle = 0.

func _introduced() -> bool:
	return lab.preferences.met_ash if ash else lab.preferences.met_ann

func greet() -> void:
	if not enabled or heard_intro: return
	heard_intro = true
	_reserve_greeting()

func _reserve_greeting() -> void:
	if _introduced():
		reserve("link",variant("link",4,2),INTRO,"link",.34,1.8)
	else:
		reserve("first_link",1,INTRO,"link",.34,1.8)

# Keep the underlying alert if only the suggested action became inaccurate.
func _current_line() -> String:
	if next==line_id("ann2_auto_armor",1) and not _evading():
		return line_id("ann2_auto_armor",2)
	if next==line_id("ann2_auto_break",1) and not _retreating():
		return line_id("ann2_auto_break",2)
	if next_scope=="stock" and next.begins_with("ann2_last_piece_"):
		var run: Run = lab.campaign
		if run.p.funds<run.price(offer_slot): return line_id("ann2_last_piece",1)
	if next==line_id("ann2_triple_done",3) and not _bonus_pending(lab.campaign):
		return line_id("ann2_triple_done",variant("ann2_triple_done",2))
	return next

func _start() -> void:
	next = _current_line()
	super._start()
	if next_scope=="link": greeting_pending = false
	elif next_scope=="stock": stock_at = timer
	elif active.begins_with("ann2_") and next_scope!="port":
		calls[next_scope] = int(calls.get(next_scope,0))+1
		if next_scope=="edge": recent["edge"] = timer
	if last_was_idle:
		# Only consume a line once it actually starts, never on a canceled request.
		idle = 0.
		idle_rest = -1.
		last_idle = active
		idle_played[active] = true
	if active.begins_with("first_link_") and not _introduced():
		if ash: lab.preferences.met_ash = true
		else: lab.preferences.met_ann = true
		lab.preferences.save()

func join_crew() -> void:
	if not enabled: return
	dismiss_idle()
	next = ""
	# A handoff is relevant only while still browsing the lobby.
	crew_handoff = active==""

func _mode() -> String:
	return "a_" if lab.campaign and lab.campaign.mode==Voyage.Mode.AUTO else "m_"

func _alone() -> bool:
	return enabled and lab.campaign!=null and not lab.campaign.cooperative and not lab.training and not lab.demo and not flow.coop.visible

func launch(plan: Voyage, first: bool) -> void:
	if not enabled: return
	next = ""
	departure_line = ""
	if plan.cooperative or not _alone(): return
	calls.clear()
	hits.clear()
	stock.clear()
	initial_count = lab.sector.outstanding() if lab.sector else 0
	kills = 0
	last_kill = -100.
	last_hit = -100.
	last_danger = -100.
	fired_at = -100.
	warn_until = -100.
	paying_time = false
	paying_heat = false
	was_locked = false
	boss_destroyed = false
	critical = lab.duel.armor<=lab.duel.pacts.armor*LOW_ARMOR
	if lab.sector and not lab.sector.target_destroyed.is_connected(destroyed):
		lab.sector.target_destroyed.connect(destroyed)
	if not first or not available(): return
	var autopilot := plan.mode==Voyage.Mode.AUTO
	var hard := plan.mode==Voyage.Mode.RUSH or plan.difficulty>=Voyage.HARD
	departure_line = "auto_launch" if autopilot else ("manual_hard" if hard else "manual_easy")

func _departure() -> void:
	# Use the optical clock, including early cuts. The pass peaks at 2.4–3.2 s.
	if flow.bridge.departing and flow.bridge.age<3.55: return
	var event := departure_line
	departure_line = ""
	reserve(event,variant(event,3 if event=="auto_launch" else 2),INTRO,"launch",.12,1.,18.)

func destroyed(_key: String, boss: bool) -> void:
	if not _alone(): return
	if boss:
		boss_destroyed = true
		var event := _mode()+"boss"
		var count := 2 if _mode()=="a_" else 3
		reserve(event,variant(event,count),OUTCOME,"result",.54,1.75,8.)

func _report(event: String, count: int, scope: String, rank: int, delay: float, first := 1) -> void:
	if not available(): return
	if calls.has(scope) and scope not in ["critical","shield","heat_cost","time_cost"]: return
	if scope=="shield" and int(calls.get(scope,0))>=2: return
	if scope=="shield" and calls.has(scope) and count==1 and int(last.get("ann2_"+event,0))==first: return
	# Several physics ticks can precede the next audio frame. An obsolete
	# higher-priority cue must not block a valid replacement in that window.
	if next!="" and not _valid(next_scope,"flight"): next = ""
	var cooldown := 24. if scope=="shield" else 20.
	var group := "ann2_"+event
	reserve(group,variant(group,count,first),rank,scope,delay,.55,cooldown)

func _retreating() -> bool:
	return lab.pilot!=null and lab.pilot.brain.choice=="escape"

func _evading() -> bool:
	return lab.pilot!=null and lab.pilot.brain.choice in ["escape","dodge"]

func _safe_lead() -> bool:
	var s: Node = lab
	if not s.sector or s.sector.boss or s.sector.intro or s.sector.voyage.expedition_offset: return false
	var left: int = s.sector.outstanding()
	return left>0 and left<=2 and left*2<=initial_count and s.duel.shield>0 and s.duel.armor>s.duel.pacts.armor*.5 and s.duel.safe_ticks>=75 and timer>=warn_until

func _advantage(auto: bool) -> void:
	if not lab.sector or initial_count<4 or lab.sector.boss or calls.has("edge"): return
	var total: int = lab.sector.main_kills
	if total==kills: return
	var pair := total-kills>=2 or timer-last_kill<=10.
	kills = total
	last_kill = timer
	# Always consume the kill count, even when critical armor rules out praise.
	if not pair or not _safe_lead() or timer-last_at<14.: return
	var rally := timer-last_danger<25.
	if auto: _report("auto_edge",1,"edge",INTRO,.85,2 if rally else 1)
	elif rally: _report("rally",2,"edge",INTRO,.85)
	else: _report("edge",3,"edge",INTRO,.85)

func in_flight(cues: Array) -> void:
	if not _alone() or lab.duel.finished or lab.duel.armor<=0: return
	var d: RefCounted = lab.duel
	var auto := _mode()=="a_"
	var fraction: float = d.armor/d.pacts.armor
	var low := fraction<=LOW_ARMOR
	if fraction>.38: critical = false
	if lab.ship.shot: fired_at = timer
	if "warn" in cues or "laser" in cues or "pin" in cues: warn_until = timer+.65
	if d.shield_damage>0:
		while not hits.is_empty() and timer-hits[0].x>1.: hits.pop_front()
		hits.append(Vector2(timer,d.shield_damage))
		last_hit = timer
	var heat: bool = d.heat_armor_cost
	var sustain: bool = d.time_armor_cost
	var start_heat := heat and not paying_heat
	var start_time := sustain and not paying_time
	var locked: bool = lab.ship.locked
	var lock_started := locked and not was_locked
	paying_heat = heat
	paying_time = sustain
	was_locked = locked
	if low or "break" in cues: last_danger = timer
	if low:
		if not critical:
			critical = true
			if auto: _report("auto_armor",1,"critical",DANGER,.07,1 if _evading() else 2)
			else: _report("armor",2,"critical",DANGER,.07)
	elif start_heat:
		_report("heat_armor",1 if auto else 2,"heat_cost",DRAIN,.1,3 if auto else 1)
	elif start_time:
		_report("borrow_hull",2,"time_cost",DRAIN,.1)
	elif "break" in cues:
		if auto:
			_report("auto_break",1,"shield",CAUTION,.09,1 if _retreating() else 2)
		else: _report("break",2,"shield",CAUTION,.09)
	elif "armor" in cues and fraction>.5 and timer-last_danger>2.:
		_report("auto_hull" if auto else "hull",1 if auto else 2,"hit",NOTICE,.15)
	elif lock_started:
		_report("hot_lock",1,"lock",CAUTION,.1)
	elif "shield" in cues and d.shield>0 and d.shield_damage>0:
		var loss := 0.
		for hit in hits: loss += hit.y
		if loss>=d.pacts.shield/3.:
			if d.shield<d.pacts.shield*.3: _report("heavy",1,"heavy",NOTICE,.17,2)
			else: _report("heavy",2,"heavy",NOTICE,.17)
	elif "pulse" in cues and timer-last_at>=12. and timer-last_danger>=5.:
		if auto and lab.sector and not lab.sector.boss and lab.sector.outstanding()<=1: return
		if lab.ship.overloaded() and lab.ship.holds_heat(true):
			_report("overload",2,"power",NOTICE,.52)
		elif auto:
			if timer-fired_at<.35: _report("auto_drive",2 if timer-last_hit<3. and fraction>.5 else 1,"power",NOTICE,.2)
		else: _report("drive",2,"power",NOTICE,.2)
	_advantage(auto)

func outcome() -> void:
	if not _alone(): return
	voyage_seen = true
	var run: Run = lab.campaign
	var auto := run.mode==Voyage.Mode.AUTO
	if lab.duel.armor<=0:
		# A fatal shot supersedes a pending kill, never a spoken line.
		next = ""
		if run.uses_defense():
			var lost := run.defense<=0
			var name_ := _mode()+("loss" if lost else "breach")
			var number := variant(name_,2)
			if not lost:
				if not warm and run.last_loss==0: number = 1
				if warm and not auto and run.wave==15: number = 1
			reserve(name_,number,OUTCOME,"result",.52,2.)
		elif warm and flow.exhausted():
			# Only this recording does not refer to a depleted defense line.
			reserve("m_loss",2,OUTCOME,"result",.52,2.)
		return
	if boss_destroyed or timer-float(recent.get("edge",-100.))<20.: return
	var event := _mode()+"clear"
	reserve(event,variant(event,2),OUTCOME,"result",.43,1.7,14.)

func port_state(run: Run) -> Array:
	if not _alone() or not flow.dock.visible or run!=lab.campaign: return []
	return [run.triples,run.offers.duplicate(),run.rolls]

func stock_arrived(run: Run, kept: Array) -> void:
	stock.clear()
	if next_scope=="stock": next = ""
	if not _alone() or run!=lab.campaign: return
	for j in run.offers.size():
		if run.offers[j] and (j>=kept.size() or kept[j]!=run.offers[j]):
			stock[j] = run.offers[j]
	stock_until = timer+10.

func _matching(run: Run, j: int, n: int) -> int:
	if j<0 or j>=run.offers.size() or run.offers[j]!=n or run.offer_elite(j) or n in run.blocked: return 0
	return run.triple_parts(n).size()

func _bonus_pending(run: Run) -> bool:
	return not run.pending.is_empty() and run.pending.front().type==0

func _shelf_open(run: Run) -> bool:
	return not flow.dock.arrival.visible and flow.dock.dialog.kind==flow.dock.Kind.NONE and run.pending.is_empty()

func _shop() -> void:
	if stock.is_empty(): return
	var run: Run = lab.campaign
	if timer>stock_until or run.locked_port():
		stock.clear()
		return
	if next!="" or not available() or not _shelf_open(run): return
	var best := 0
	for j: int in stock:
		var count := _matching(run,j,stock[j])
		if count>best or (count==2 and best==2 and run.price(j)<run.price(offer_slot)):
			best = count
			offer_slot = j
			offer_id = stock[j]
	stock.clear()
	if best==0 or timer-stock_at<12.: return
	var event := "ann2_last_piece" if best==2 else "ann2_owned"
	var choices := 1 if best==2 and run.p.funds<run.price(offer_slot) else 3
	reserve(event,variant(event,choices),INTRO,"stock",.75,.6)

func port_change(run: Run, before: Array) -> void:
	if before.is_empty() or run!=lab.campaign or not flow.dock.visible or not _alone(): return
	if run.triples>before[0]:
		stock.clear()
		if next_scope=="stock": next = ""
		reserve("ann2_triple_done",variant("ann2_triple_done",3 if _bonus_pending(run) else 2),NOTICE,"port",.24,1.1,12.)
	elif run.rolls!=before[2]:
		stock_arrived(run,[])
	elif run.offers!=before[1]:
		# Buying from another slot leaves an announced match on the shelf.
		for j in run.offers.size():
			if run.offers[j]==before[1][j]: continue
			if run.offers[j]:
				stock[j] = run.offers[j]
				stock_until = timer+10.
			else: stock.erase(j)
			if j==offer_slot and next_scope=="stock": next = ""

func _valid_report(context: String) -> bool:
	var d: RefCounted = lab.duel
	var remaining: float = bank[next].length+.15
	if d.finished or d.armor<=0: return false
	if context=="critical":
		return d.armor<=d.pacts.armor*LOW_ARMOR
	if d.armor<=d.pacts.armor*LOW_ARMOR: return false
	match context:
		"shield": return d.shield<=0
		"hit": return d.shield<=0 and d.armor>d.pacts.armor*.5
		"heat_cost": return paying_heat and not lab.ship.locked
		"time_cost": return paying_time and d.sustaining_time
		"lock": return lab.ship.locked and (lab.ship.lock_steps-lab.ship.quiet)/60.>=remaining
	if timer<warn_until or paying_heat or paying_time: return false
	match context:
		"edge":
			var run: Run = lab.campaign
			return _safe_lead() and (not run.uses_defense() or run.clock_left(lab.tick)>=remaining*1000.)
		"heavy": return d.shield>0
		"power":
			if lab.ship.locked or d.pulse/60.<remaining+.15: return false
			if next.begins_with("ann2_overload"): return lab.ship.overloaded() and timer-fired_at<.35
			return _mode()!="a_" or timer-fired_at<.35
	return false

func _where() -> String:
	if not focused or lab.exiting or lab.halted or flow.settings.visible or flow.builds.visible: return ""
	if flow.coop.visible:
		return "crew" if not flow.coop.party else ""
	if lab.campaign and lab.campaign.cooperative: return ""
	if flow.contracts.visible and not flow.contracts.readonly: return "bridge"
	if flow.bridge.visible:
		var bridge: Control = flow.bridge
		if bridge.closing or bridge.silent: return ""
		if bridge.departing: return "flight"
		if bridge.cold: return "window"
		match bridge.panel.page:
			"home": return "home"
			"solo": return "mode"
			"plugins","factions","enemies": return "catalog"
			"settings","quit": return ""
		return "bridge"
	if flow.book.visible or flow.bans.visible or flow.approach.visible or flow.desk.visible: return ""
	if not _alone(): return ""
	if flow.dock.visible: return "port"
	if lab.duel.finished: return "result"
	if lab.menu or not lab.sector: return ""
	return "flight"

func _valid(context: String, place: String) -> bool:
	match context:
		"link": return place in ["window","home","mode","bridge","catalog"]
		"launch": return place=="flight" and not lab.duel.finished
		"result": return place=="result" or (place=="flight" and boss_destroyed)
		"stock":
			if place!="port": return false
			var run: Run = lab.campaign
			if run.locked_port() or not _shelf_open(run): return false
			var third := next.begins_with("ann2_last_piece_")
			return _matching(run,offer_slot,offer_id)==(2 if third else 1)
		"shield","critical","hit","heavy","power","edge","lock","time_cost","heat_cost":
			return place=="flight" and _valid_report(context)
		_: return place==context

func _idle_line(place: String) -> String:
	# The ID prefix records the original script category, not the current screen.
	# Draw from real keys: new warm stories have gaps and no system counterparts.
	var marker := "_warm_" if warm else "_sys_"
	var candidates: Array[String] = []
	var fresh: Array[String] = []
	for id: String in bank:
		var group := id.get_slice(marker,0)
		if group not in ["window","console","catalog","dock"] or id==last_idle: continue
		if not warm:
			# Status reports must still describe the hardware in use.
			if group=="dock" or (group=="catalog" and place!="catalog"): continue
			if id=="window_sys_3" and place!="window": continue
		if not voyage_seen and id in ["catalog_warm_1","catalog_warm_2","catalog_warm_32"]: continue
		candidates.append(id)
		if not idle_played.has(id): fresh.append(id)
	if fresh.is_empty():
		idle_played.clear()
		fresh = candidates
	return fresh[rng.randi_range(0,fresh.size()-1)] if not fresh.is_empty() else ""

func _idle_call(place: String, delta: float) -> void:
	if place=="" or (last_was_idle and active!=""): return
	# One clock from cockpit entry, independent of navigation and input.
	if idle_rest>=0.:
		idle_rest = maxf(0.,idle_rest-delta)
		if idle_rest>0.: return
	else:
		idle = minf(IDLE_DELAY,idle+delta)
		if idle<IDLE_DELAY: return
	if next!="" or not available(): return
	var key := _idle_line(place)
	if key!="": reserve_line(key,IDLE,place,0.,1.1)

func _in_cockpit() -> bool:
	if not lab.menu or lab.campaign!=null or lab.training or lab.demo or flow.coop.visible: return false
	if flow.bridge.departing or flow.bridge.closing: return false
	return flow.bridge.visible or flow.book.visible or flow.records.visible or flow.settings.visible or flow.desk.visible or flow.contracts.visible

func advance(delta: float) -> void:
	if not enabled: return
	var place := _where()
	# A launch flyby also uses the bridge, but belongs to the active voyage.
	var in_menu := _in_cockpit()
	if not in_menu:
		greeting_pending = false
		dismiss_idle()
	audible = not lab.audio.muted and lab.preferences.levels[0]>0 and lab.preferences.levels[3]>0
	captions = not lab.preferences.captions_off
	# Freeze both the reservation expiry and the audio/caption timeline.
	if not focused and (in_menu or _in_lobby()) and not lab.exiting and (audible or captions): return
	# Silent screens forbid new lines, but keep the audio and captions running.
	if not focused or lab.exiting or not (audible or captions):
		if active!="" or next!="": reset_channel()
		place = ""
	if next!="" and (place=="" or not _valid(next_scope,place)): next = ""
	if crew_handoff:
		if place!="crew": crew_handoff = false
		elif available():
			crew_handoff = false
			reserve("coop",variant("coop",3),CAUTION,"crew",.2,1.,45.)
	if place=="flight" and _alone():
		if departure_line!="": _departure()
	else: departure_line = ""
	if place=="port" and _alone(): _shop()
	if in_menu and focused and not lab.exiting and not lab.halted and not flow.bridge.silent and (audible or captions):
		if greeting_pending:
			if _valid("link",place) and next=="" and available(): _reserve_greeting()
		else:
			var topic := "catalog" if flow.book.visible else place
			_idle_call("bridge" if topic=="" else topic,delta)
	if place=="window": caption_y = 810.
	elif place=="flight": caption_y = 130.
	else: caption_y = 1014.
	# Only playback completion starts the next rest. Scene cuts run before mix.
	var speaking_idle := last_was_idle and active!=""
	mix(delta)
	if speaking_idle and active=="":
		idle_rest = rng.randf_range(IDLE_REST_MIN,IDLE_REST_MAX)
