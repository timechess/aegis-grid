extends "res://src/audio/AnnChannel.gd"

# Listen to committed presentation events. Never draw from the voyage RNG
# or change a decision, a clock, a network message or a save checkpoint.
const Run := preload("res://src/campaign/DockRun.gd")
const Voyage := Run.Voyage
const Rhythm := preload("res://src/flight/PilotRhythm.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const LOW_ARMOR := .25
const STACK_GAIN := 12
const IDLE_DELAY := {"window":20.,"home":32.,"mode":32.,"catalog":35.}
const IDLE_REST_MIN := 20.
const IDLE_REST_MAX := 30.
var flow: Control
var lab: Node
var heard_intro := false
var focused := true
var idle := 0.
var idle_place := ""
var idle_rest := -1.
var idle_played := {}
var last_idle := ""
var departure_line := ""
var pilot_interval := -1
var last_grade := -1
var critical := false
var boss_destroyed := false
var voyage_seen := false

func attach(owner_flow: Control) -> void:
	flow = owner_flow
	lab = flow.lab
	flow.bridge.assistant_chosen.connect(select_voice)
	flow.bridge.optics_online.connect(greet)
	flow.bridge.hidden.connect(dismiss_idle)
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
	if not value:
		departure_line = ""
		reset_channel()
	idle = 0.

func dismiss_idle() -> void:
	super.dismiss_idle()
	idle = 0.
	idle_place = ""
	idle_rest = -1.

func select_voice(kind: bool) -> void:
	reset_channel()
	enabled = true
	warm = kind
	recent.clear()
	last.clear()
	idle_played.clear()
	last_idle = ""
	idle_rest = -1.
	heard_intro = false
	idle = 0.

func greet() -> void:
	if not enabled or heard_intro: return
	heard_intro = true
	if lab.preferences.met_ann:
		reserve("link",variant("link",4,2),INTRO,"link",.34,1.8)
	else:
		reserve("first_link",1,INTRO,"link",.34,1.8)

func _start() -> void:
	super._start()
	if last_was_idle:
		# Only consume a line once it actually starts, never on a canceled request.
		last_idle = active
		idle_played[active] = true
	if active.begins_with("first_link_") and not lab.preferences.met_ann:
		lab.preferences.met_ann = true
		lab.preferences.save()

func join_crew() -> void:
	if not enabled: return
	next = ""
	reserve("coop",variant("coop",3),CAUTION,"crew",.2,1.,45.)

func _mode() -> String:
	return "a_" if lab.campaign and lab.campaign.mode==Voyage.Mode.AUTO else "m_"

func _alone() -> bool:
	return enabled and lab.campaign!=null and not lab.campaign.cooperative and not lab.training and not lab.demo and not flow.coop.visible

func launch(plan: Voyage, first: bool) -> void:
	if not enabled: return
	next = ""
	departure_line = ""
	if plan.cooperative or not _alone(): return
	pilot_interval = -1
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

func destroyed(key: String, boss: bool) -> void:
	if not _alone(): return
	if boss:
		boss_destroyed = true
		var event := _mode()+"boss"
		var count := 2 if _mode()=="a_" else 3
		reserve(event,variant(event,count),OUTCOME,"result",.54,1.75,8.)
	elif key in Stats.ELITE:
		var event := _mode()+"elite"
		reserve(event,variant(event,2 if _mode()=="a_" else 3),NOTICE,"fight",.26,.6,22.)

func in_flight(cues: Array) -> void:
	if not _alone() or lab.duel.finished or lab.duel.armor<=0: return
	var prefix := _mode()
	var low: bool = lab.duel.armor<=lab.duel.pacts.armor*LOW_ARMOR
	if low and not critical:
		critical = true
		var name_ := prefix+"armor"
		reserve(name_,variant(name_,2),DANGER,"critical",.07,.78,20.)
	elif "break" in cues:
		var name_ := prefix+"shield"
		reserve(name_,variant(name_,2),CAUTION,"shield",.085,.7,16.)
	elif "pulse" in cues:
		var name_ := prefix+"drive"
		reserve(name_,variant(name_,2 if prefix=="a_" else 3),NOTICE,"drive",.19,.58,25.)
	elif "armor" in cues and not low:
		var name_ := prefix+"hit"
		reserve(name_,variant(name_,2 if prefix=="a_" else 3),NOTICE,"fight",.14,.52,28.)
	if lab.duel.armor>lab.duel.pacts.armor*.38: critical = false

func _grade() -> void:
	if not lab.pilot or lab.duel.finished or lab.sector.intro or lab.tick<180: return
	var rhythm: Rhythm = lab.pilot.rhythm
	if rhythm.start==pilot_interval or rhythm.until<0: return
	pilot_interval = rhythm.start
	if rhythm.grade==last_grade or Rhythm.DURATION[rhythm.grade]-rhythm.age<180: return
	var event: String = ["a_regular","a_ace","a_rookie"][rhythm.grade]
	if timer-float(recent.get("pilot",-100.))<48.: return
	if reserve(event,variant(event,2),INTRO,"grade",.35,.68):
		last_grade = rhythm.grade
		recent["pilot"] = timer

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
			if not lost and not auto and warm and (run.wave==15 or run.endless): number = 1
			reserve(name_,number,OUTCOME,"result",.52,2.)
		elif warm and flow.exhausted() and not (run.rush and run.rush.practice):
			# Only this recording does not refer to a depleted defense line.
			reserve("m_loss",2,OUTCOME,"result",.52,2.)
		return
	if boss_destroyed: return
	var event := _mode()+"clear"
	reserve(event,variant(event,2),OUTCOME,"result",.43,1.7,14.)

func port_state(run: Run) -> Array:
	if not _alone() or not flow.dock.visible or run!=lab.campaign: return []
	var flags := 0
	for t in run.p.NAMES.size():
		if run.p.active(t): flags |= 1<<t
	return [run.triples,flags,run.p.layers.duplicate()]

func port_change(run: Run, before: Array) -> void:
	if before.is_empty() or not flow.dock.visible or not _alone(): return
	if run.triples>before[0]:
		var choice: bool = not run.pending.is_empty() and run.pending.front().type==0
		reserve("triple",variant("triple",2 if choice else 1),NOTICE,"port",.24,1.1,12.)
		return
	var activated := false
	var stacks := 0
	for t in run.p.NAMES.size():
		if not run.p.active(t): continue
		if (int(before[1])&(1<<t))==0: activated = true
		stacks += maxi(0,run.p.layers[t]-before[2][t])
	if activated or stacks>=STACK_GAIN:
		reserve("faction",1 if activated else 2,INTRO,"port",.23,.72,23.)

func _where() -> String:
	if not focused or lab.exiting or lab.halted or flow.settings.visible or flow.builds.visible: return ""
	if flow.coop.visible:
		return "crew" if not flow.coop.party else ""
	if lab.campaign and lab.campaign.cooperative: return ""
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
		"shield": return place=="flight" and lab.duel.shield<=0
		"critical": return place=="flight" and critical
		"drive": return place=="flight" and lab.duel.pulse>0
		"fight": return place=="flight"
		"grade": return place=="flight" and lab.pilot!=null and lab.pilot.rhythm.grade==last_grade
		_: return place==context

func _idle_line(place: String) -> String:
	# The ID prefix records the original script category, not the current screen.
	# Draw from real keys: new warm stories have gaps and no system counterparts.
	var marker := "_warm_" if warm else "_sys_"
	var candidates: Array[String] = []
	var fresh: Array[String] = []
	for id: String in Bank:
		var group := id.get_slice(marker,0)
		if group not in ["window","console","catalog","dock"] or id==last_idle: continue
		if not warm:
			# Status reports must still describe the hardware in use.
			if group=="dock" or (group=="catalog" and place!="catalog"): continue
			if id=="window_sys_3" and place!="window": continue
		if id=="catalog_warm_1" and not voyage_seen: continue
		candidates.append(id)
		if not idle_played.has(id): fresh.append(id)
	if fresh.is_empty():
		idle_played.clear()
		fresh = candidates
	return fresh[rng.randi_range(0,fresh.size()-1)] if not fresh.is_empty() else ""

func _idle_call(place: String, delta: float) -> void:
	if idle_place!=place:
		idle_place = place
		idle = 0.
	if not IDLE_DELAY.has(place) or next!="" or (last_was_idle and active!=""): return
	# Page dwell starts the first story. Later pauses belong to the shared pool.
	var continuing := idle_rest>=0.
	if continuing:
		idle_rest = maxf(0.,idle_rest-delta)
		if idle_rest>0.: return
	else:
		idle += delta
		if idle<IDLE_DELAY[place]: return
	if not available():
		idle = 0.
		return
	if timer-last_at<18.: return
	var key := _idle_line(place)
	if key!="" and reserve_line(key,IDLE,place,0. if continuing else .18,1.1):
		idle = 0.
		idle_rest = -1.

func advance(delta: float) -> void:
	if not enabled: return
	var place := _where()
	# A launch flyby also uses the bridge, but belongs to the active voyage.
	var in_menu: bool = flow.bridge.visible and not flow.bridge.departing and lab.menu and lab.campaign==null
	if not in_menu: dismiss_idle()
	audible = not lab.audio.muted and lab.preferences.levels[0]>0 and lab.preferences.levels[3]>0
	captions = not lab.preferences.captions_off
	# Silent screens forbid new lines, but keep the audio and captions running.
	if not focused or lab.exiting or not (audible or captions):
		if active!="" or next!="": reset_channel()
		place = ""
	if next!="" and (place=="" or not _valid(next_scope,place)): next = ""
	if place=="flight" and _alone():
		if departure_line!="": _departure()
		if not flow.bridge.departing: _grade()
	else: departure_line = ""
	_idle_call(place if in_menu else "",delta)
	if place=="window": caption_y = 810.
	elif place=="flight": caption_y = 130.
	else: caption_y = 1014.
	# Only playback completion starts the next rest. Scene cuts run before mix.
	var speaking_idle := last_was_idle and active!=""
	mix(delta)
	if speaking_idle and active=="":
		idle_rest = rng.randf_range(IDLE_REST_MIN,IDLE_REST_MAX)
