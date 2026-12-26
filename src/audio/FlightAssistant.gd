extends "res://src/audio/AnnChannel.gd"

# Listen to committed presentation events. Never draw from the voyage RNG
# or change a decision, a clock, a network message or a save checkpoint.
const Run := preload("res://src/campaign/DockRun.gd")
const Voyage := Run.Voyage
const Rhythm := preload("res://src/flight/PilotRhythm.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const LOW_ARMOR := .25
const STACK_GAIN := 12
const IDLE_DELAY := {"window":20.,"home":32.,"mode":32.,"catalog":35.,"port":40.}
var flow: Control
var lab: Node
var heard_intro := false
var focused := true
var idle := 0.
var idle_place := ""
var idle_sent := false
var pointer := Vector2.INF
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
	lab.audio.silenced.connect(reset_channel)
	get_window().focus_exited.connect(_focus.bind(false))
	get_window().focus_entered.connect(_focus.bind(true))

func _focus(value: bool) -> void:
	focused = value
	if not value:
		departure_line = ""
		reset_channel()
	idle = 0.

func select_voice(kind: bool) -> void:
	reset_channel()
	enabled = true
	warm = kind
	recent.clear()
	last.clear()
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
	if active.begins_with("first_link_") and not lab.preferences.met_ann:
		lab.preferences.met_ann = true
		lab.preferences.save()

func activity(event: InputEvent) -> void:
	if not enabled: return
	if event is InputEventMouseMotion:
		if pointer.distance_squared_to(event.position)<144.: return
		pointer = event.position
	elif not event.is_pressed() or event.is_echo(): return
	idle = 0.
	if next_priority==IDLE: next = ""

func join_crew() -> void:
	if not enabled: return
	reset_channel()
	reserve("coop",variant("coop",3),CAUTION,"crew",.2,1.,45.)

func _mode() -> String:
	return "a_" if lab.campaign and lab.campaign.mode==Voyage.Mode.AUTO else "m_"

func _alone() -> bool:
	return enabled and lab.campaign!=null and not lab.campaign.cooperative and not lab.training and not lab.demo and not flow.coop.visible

func launch(plan: Voyage, first: bool) -> void:
	if not enabled: return
	reset_channel()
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
		var number := variant(event,count)
		if warm and _mode()=="m_" and number==2 and lab.duel.armor<lab.duel.pacts.armor*.5: number = 1
		reserve(event,number,OUTCOME,"result",.54,1.75,8.)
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
		# A fatal shot takes precedence even if the boss died on that tick.
		next = ""
		fade_out()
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

func _idle_call(place: String, delta: float) -> void:
	if idle_place!=place:
		idle_place = place
		idle = 0.
		idle_sent = false
	if idle_sent or not IDLE_DELAY.has(place): return
	if place=="port" and (flow.dock.drafting or flow.dock.arrival.visible or flow.dock.modal!="" or not flow.dock.r.pending.is_empty()):
		idle = 0.
		return
	idle += delta
	if idle<IDLE_DELAY[place]: return
	# Reaching the idle threshold during a line or its gap consumes the event.
	# Do not speak later just because the channel reopened.
	if not available():
		idle_sent = true
		return
	if timer-last_at<18. or timer-float(recent.get("idle",-120.))<65.: return
	var group := place
	var number := 1
	match place:
		"window": number = variant("window",3)
		"home","mode":
			group = "console"
			number = variant(group,2) if warm else (2 if place=="mode" else 1)
		"catalog": number = variant(group,2) if voyage_seen or not warm else 2
		"port":
			group = "dock"
			var run: Run = lab.campaign
			var fitted := false
			for slot in 8:
				if run.at(slot): fitted = true
			number = variant(group,2) if fitted or warm else 1
			if warm and run.wave<=1: number = 2
	if reserve(group,number,IDLE,place,.18,1.1,90.):
		idle_sent = true
		recent["idle"] = timer

func advance(delta: float) -> void:
	if not enabled: return
	var place := _where()
	audible = not lab.audio.muted and lab.preferences.levels[0]>0 and lab.preferences.levels[3]>0
	captions = not lab.preferences.captions_off
	if place=="" or not (audible or captions):
		timer += delta
		if active!="" or next!="": reset_channel()
		departure_line = ""
		idle_place = ""
		return
	if next!="" and not _valid(next_scope,place): next = ""
	if active!="" and not _valid(scope,place): fade_out()
	if place=="flight" and _alone():
		if departure_line!="": _departure()
		if not flow.bridge.departing: _grade()
	else: departure_line = ""
	_idle_call(place,delta)
	if place=="window": caption_y = 810.
	elif place=="flight": caption_y = 130.
	else: caption_y = 1014.
	mix(delta)
