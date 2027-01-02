extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const Party := preload("Party.gd")
const Room := Party.Room
const Routes := Room.Rules
const Run := preload("res://src/campaign/DockRun.gd")
const Stacks := preload("res://src/campaign/StackReport.gd")
const Sector := preload("res://src/combat/Sector.gd")
const Front := preload("Front.gd")
const Live := preload("LiveView.gd")
const Chart := preload("res://src/ui/StarChart.gd")
const Art := preload("SquadArt.gd")
const RelayConsole := preload("RelayConsole.gd")
const Lettering := preload("res://src/ui/bridge/Type.gd")
const Directory := preload("LanDirectory.gd")
const PAGE_SIZE := 4
var directory := Directory.new()
var automatic := false
var room_page := 0
var art := Art.new()
var console := RelayConsole.new()
var sky := preload("../ui/PortSky.gd").new()
var sky_sample := 0.
var flow: Variant
var lab: Variant
var party: Party
var front := Front.new()
var live := Live.new()
var sharing := preload("ShareDial.gd").new()
var share_offered := false
const PortView := preload("PortView.gd")
var port_view: PortView
var next_port_sync := 0
var fallen_at := {}
var distant := Live.Feedback.new()
var defeating := false
var previews := Node2D.new()
var boss_contact := preload("BossContact.gd").new()
var bounty_cue := preload("BountyCue.gd").new()
var input_name := LineEdit.new()
var host_port := LineEdit.new()
var input_ip := LineEdit.new()
var join_port := LineEdit.new()
var serial := -1
var local_done := false
var flight_returns := 0
var confirm_leave := false
var observer := false
var chosen_camera := 0
var last_frame := -1
var tail_epoch := -1
var tail_until := 0.0
var relay_left := 0
var panel_rev := -1
var panel_second := -1
var clock := 0.0
var since := 0.0
var toast := ""
var toast_until := 0.0
var preview := -1
var pick_sent := false
var sealed := false
var zones := {}
var focus := ""
var prompt := ""
var cursor := Vector2.INF
var reconnecting := false
var receipts := 0
var clearing := false
var landed_wave := -1
var receipt: Stacks
var offset: Vector2:
	get: return (size-Vector2(1920,1080))/2
var state: Dictionary:
	get: return party.room.s if party else {}
var me: int:
	get: return party.self_id if party else 0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)
	sky.hide()
	add_child(sky)
	live.show_behind_parent = true
	add_child(live)
	sharing.show_behind_parent = true
	add_child(sharing)
	sharing.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sharing.hide()
	# A paused feed has no packets to carry a change in the room's aspect.
	resized.connect(func() -> void: live.viewport_size = size)
	console.c = self
	add_child(console)
	add_child(distant)
	distant.hide()
	previews.hide()
	add_child(previews)
	add_child(boss_contact)
	boss_contact.hide()
	add_child(bounty_cue)
	for box: LineEdit in [input_name,host_port,input_ip,join_port]:
		box.max_length = 12 if box==input_name else (48 if box==input_ip else 10)
		box.add_theme_font_override("font",Lettering.body() if box==input_name else console.mono)
		box.add_theme_font_size_override("font_size",26 if box==input_name else 24)
		box.add_theme_color_override("font_color",Chart.WHITE)
		box.add_theme_color_override("font_placeholder_color",Color(Chart.DIM,0.85))
		box.add_theme_color_override("caret_color",Chart.MINT)
		for k: String in ["normal","focus","read_only"]: box.add_theme_stylebox_override(k,StyleBoxEmpty.new())
		box.text_submitted.connect(_submitted)
		add_child(box)
	input_ip.text_changed.connect(_split_endpoint)
	for field: LineEdit in [host_port,input_ip,join_port]:
		field.focus_entered.connect(console.channel.bind(field!=host_port))
	art.c = self

func _split_endpoint(value: String) -> void:
	var parts := value.strip_edges().split(":")
	if parts.size()==2 and Party.Radio.valid_host(parts[0]):
		input_ip.text = parts[0]
		join_port.text = parts[1]
		input_ip.caret_column = input_ip.text.length()
		if parts[1].is_empty() and input_ip.has_focus(): join_port.grab_focus()

func _submitted(_text: String) -> void:
	if input_name.has_focus():
		var next := input_ip if console.receiving else host_port
		next.grab_focus()
		next.select_all()
	elif host_port.has_focus(): execute("host")
	elif input_ip.has_focus() and not Party.Radio.parse_port(join_port.text): join_port.grab_focus()
	else: execute("join")

func open(auto_flight := false) -> void:
	automatic = auto_flight
	lab = flow.lab
	input_name.text = Lex.line("default_callsign",Lex.english)%randi_range(1,99)
	host_port.text = ""
	input_ip.text = ""
	join_port.text = ""
	_open_search(false)

func _open_search(receiving: bool) -> void:
	directory.close()
	directory.prefix = Directory.AUTO_PREFIX if automatic else Directory.PREFIX
	flow.bridge.cover()
	flow.gate.finish()
	flow.wave_cue.finish()
	console.reset()
	console.receiving = receiving
	cursor = Vector2.INF
	receipt = null
	clearing = false
	material = null
	front = Front.new()
	observer = false
	reconnecting = false
	local_done = false
	confirm_leave = false
	chosen_camera = 0
	serial = -1
	toast = ""
	clock = 0
	since = 0
	show()
	set_process(true)
	_browse()
	queue_redraw()

func _browse() -> void:
	room_page = 0
	zones.clear()
	prompt = ""
	focus = "join" if console.receiving else "host"
	_fields(true)
	directory.browse()

func last_page() -> int:
	return maxi(0,(directory.rooms.size()-1)/PAGE_SIZE)

func _turn_page(delta: int) -> void:
	room_page = clampi(room_page+delta,0,last_page())
	zones.clear()
	focus = ""
	queue_redraw()

func _join_listing(key: String) -> void:
	if party or not directory.rooms.has(key): return
	var entry: Dictionary = directory.rooms[key]
	if entry.count>=Routes.CAPACITY or Time.get_ticks_msec()-entry.seen>=Directory.STALE: return
	input_ip.text = entry.ip
	join_port.text = str(entry.port)
	connect_party(false)

func _fields(value: bool) -> void:
	var boxes := [input_name,host_port,input_ip,join_port]
	for i in boxes.size():
		var box: LineEdit = boxes[i]
		box.visible = value
		if value:
			var bounds: Rect2 = RelayConsole.FIELDS[i]
			box.position = offset+bounds.position+Vector2(18,10)
			box.size = bounds.size-Vector2(36,20)
	if value:
		input_name.placeholder_text = Lex.line("coop_session_callsign",Lex.english)
		input_ip.placeholder_text = Lex.line("coop_session_ip_or_paste_ip_port",Lex.english)
		host_port.placeholder_text = Lex.line("coop_session_auto",Lex.english)
		join_port.placeholder_text = Lex.line("coop_session_port",Lex.english)

func connect_party(hosting := true) -> void:
	if party: return
	console.channel(not hosting)
	if not hosting:
		_split_endpoint(input_ip.text)
		if not Party.Radio.valid_host(input_ip.text.strip_edges()):
			input_ip.grab_focus()
			input_ip.select_all()
			_note(Lex.line("coop_session_enter_the_host_s_ipv4_address",Lex.english))
			return
	var box := host_port if hosting else join_port
	var port := Party.Radio.parse_port(box.text)
	# Only a blank host field requests an ephemeral port. Reject a typed 0.
	if not port and not (hosting and box.text.strip_edges().is_empty()):
		box.grab_focus()
		box.select_all()
		_note(Lex.line("coop_session_enter_a_port_from_to",Lex.english))
		return
	var endpoint := "" if hosting else "%s:%d"%[input_ip.text.strip_edges(),port]
	directory.close()
	_fields(false)
	zones.clear()
	party = Party.new()
	party.open(input_name.text,endpoint,false,port,automatic)
	since = clock
	focus = ""
	toast = ""

func leave() -> void:
	directory.close()
	confirm_leave = false
	zones.clear()
	prompt = ""
	focus = ""
	if party:
		if party.joined() and lab.sector:
			var d: Sector = lab.sector
			if (state.stage=="boss" and d.boss) or (state.stage=="relay" and d.relay):
				combat_step(true)
		party.leave()
		lab.waiting = true
		if not party.closed: return
	_return_title()

func _return_title() -> void:
	bounty_cue.finish()
	sharing.close()
	fallen_at.clear()
	if port_view: port_view.clear_view()
	flow.dock.wing.seat = 0
	flow.comms.finish()
	directory.close()
	if party: party.close()
	party = null
	material = null
	_finish_defeat()
	live.reset(0)
	_fields(false)
	console.reset()
	zones.clear()
	hide()
	set_process(false)
	flow.dock.arrival.finish()
	flow.dock.hide()
	flow.bans.hide()
	flow.gate.finish()
	lab.campaign = null
	lab.waiting = false
	flow.title()

func _exit_tree() -> void:
	directory.close()
	if party: party.close()

func _note(text_: String) -> void:
	toast = text_
	toast_until = clock+2.8

func in_session() -> bool:
	return party and party.joined() and not party.closing and not party.closed and party.problem==""

func port_locked() -> bool:
	return in_session() and not party.paused and state.stage=="dock" and state.pilots[me].life>0 and (sealed or party.room.port_locked())

func _port_clock() -> void:
	if state.stage!="dock" or party.paused or state.pilots[me].life<=0:
		flow.gate.port(-1,lab.steady)
		return
	if not sealed and party.room.port_locked():
		sealed = true
		confirm_leave = false
		flow.comms.cancel()
		flow.bans.hide()
		flow.builds.close()
		flow.dock.seal_market()
		lab.audio.notify("ui_clasp")
	var ms := party.room.remaining()
	flow.gate.port(mini(ms,Room.Rules.PORT_LOCK_MS) if sealed else ms,lab.steady,self)

func toggle_ready() -> void:
	if not party or not party.joined() or port_locked(): return
	if state.stage=="dock" and not lab.campaign.pending.is_empty(): return
	var status := [not state.pilots[me].ready]
	if state.stage=="lobby" and status[0]: status.append(Run.Strategy.ribbons(flow.session.strategy_clears()))
	if party.action("ready",status): lab.audio.notify("ui_clasp")

func _port() -> void:
	flow.bans.hide()
	if not lab.campaign:
		lab.campaign = Run.new()
		lab.campaign.cooperative = true
		lab.campaign.mode = Run.Mode.AUTO if automatic else Run.Mode.STANDARD
		lab.campaign.set_bans(state.bans)
		lab.campaign.choose_strategy(state.pilots[me].strategy)
		lab.campaign.tactics.frame = state.pilots[me].frame
		lab.campaign.schedule = state.bosses.duplicate()
		lab.campaign.stock_rng.randomize()
	var run: Run = lab.campaign
	run.defense = state.pilots[me].life
	if run.wave==state.wave: return
	run.lane = state.lanes[me]
	run.bounty = state.pilots[me].pay
	var delivery: int = state.gifts.get(me,0)
	flow.rest(landed_wave==run.wave and run.wave>0)
	landed_wave = -1
	if delivery: run.reward(delivery,false)
	flow.dock.queue_redraw()

func _share_panel() -> void:
	var draft: Dictionary = state.draft
	# A private market may still be completing a forced choice at timeout.
	# Publish only the resulting active minors, once the market is sealed.
	if not party.paused and not share_offered and party.room.current_pick() and state.pilots[me].life>0:
		if not draft.offers.has(me) and not draft.picks.has(me):
			var run: Run = lab.campaign
			run.finish_orders()
			share_offered = party.action("share_offer",[Room.Share.offer(run.p)])
	sharing.present(party.room,me,0.0 if lab.steady else clock,focus,pick_sent or party.paused!=0)

func _launch(from_dock: bool) -> void:
	var run: Run = lab.campaign
	flow.bans.hide()
	flow.dock.arrival.finish()
	flow.dock.hide()
	run.finish_orders()
	# Apply after private orders, before the one departure settlement.
	# Support is a battle effect, never an inventory or stack transaction.
	run.p.team_support = state.core.get("support",{}).duplicate(true)
	if not run.p.team_support.is_empty(): run.p.compile_stats()
	run.lane = state.lanes[me]
	run.voyage = Run.Voyage.new(state.wave,run.fleet_rng,party.room.head(),null,0,0,run.lane,state.difficulty,run.mode)
	run.leave()
	front = Front.new()
	flight_returns = 0
	local_done = false
	flow.launch(run.voyage,from_dock)
	if flow.gate.departing(): flow.gate.set_process(false)
	last_frame = -1

func _resume() -> void:
	# A replacement pilot takes a live field with no spawn grace.
	clearing = false
	flow.wave_cue.finish()
	lab.restore_fire()
	front.enter(lab.sector,lab.ship,state)
	if lab.fx: lab.fx.enter_relay()
	_show_flight()

func _return_if_due() -> void:
	if state.stage!="boss" or state.wave!=15 or not party.room.playing(me): return
	var count: int = state.pilots[me].get("returns",0)
	if count<=flight_returns: return
	flight_returns = count
	party.watching = 0
	live.reset(0)
	party.radio.frames.clear()
	last_frame = -1
	flow.builds.close()
	flow.wave_cue.finish()
	flow.last_report = null
	receipt = null
	confirm_leave = false
	clearing = false
	lab.restore_fire()
	Front.revive(lab.sector,lab.ship,state.core)
	if lab.fx:
		# Cut position-bound effects before the first step at the new spawn.
		# Keep per-battle counters, cooldowns and the original enemy roster.
		lab.fx.hull.reset_batch()
		lab.fx.exhaust.reset_batch()
		lab.fx.live_fire = false
		lab.fx.rays.clear()
		lab.fx.flight.owed = 0.0
		lab.fx.flight.deferred = 0.0
	_show_flight()

func _show_flight() -> void:
	if automatic: lab.begin_auto_flight()
	if lab.clock_show: lab.clock_show.reset()
	lab.ship.shot = false
	lab.hull.clear_flash()
	lab.feedback.clear()
	lab.threat_layer.layer = 2
	lab.clear_rounds()
	lab.trail.clear(lab.ship.drift_count)
	lab.wake.clear()
	lab.hull.show()
	lab.rings.show()
	lab.wake.show()
	lab.waiting = false
	lab.set_halt(false)
	lab._sync(true)
	local_done = false
	lab.audio.notify("ui_launch")
	flow.dissolve(0.15)

# The room has already closed scoring. Leave the actual flight scene
# visible until the solo game's boss-specific fragments have dispersed.
func _defeat_boss() -> void:
	defeating = true
	var d: Sector = lab.sector
	var key: String = state.core.key
	if live.visible and live.sector.boss and live.sector.boss.core.k==key:
		live.collapse()
	elif not observer and not local_done and d and d.boss and d.boss.core.k==key and state.core.names.has(me):
		live.reset(0)
		Front.shared(d,state.core)
		lab.clear_rounds()
		lab._present("win",d.sentry,-lab.ship.gun)
		lab._finish_combat()
		lab._sync(true)
		lab.discharge.hide()
		return
	else:
		# A pilot still facing guards has no local boss or body parts.
		# Play this boss's own finale over the chart without spawning one.
		live.reset(0)
		distant.position = size/2
		distant.scale = Vector2.ONE*0.68
		distant.accent = Chart.GOLD
		distant.receive("collapse",Vector2.ZERO,Vector2.LEFT,0,lab.ship.tune,false)
		var flash := distant.events.back() as Live.Feedback.Flash
		flash.encounter = key
		flash.reduced = lab.steady
		distant.show()
	lab.audio.trick("collapse",0)
	lab.audio.cue("win")

func _finish_defeat() -> void:
	defeating = false
	if live.collapsing: live.reset(0)
	distant.clear()
	distant.hide()

func _announce_pick() -> void:
	if state.stage=="bounty": art.prepare_bounty(state.draft.cards)
	var mine := party.room.current_pick()==me
	if mine and state.stage=="bounty":
		bounty_cue.begin(lab.steady)
		lab.audio.notify("ui_bounty")
	else:
		if state.draft.cursor==0: flow.dissolve(0.18)
		lab.audio.notify("ui_discovery" if mine else "ui_clasp")

func _return_passage() -> void:
	if state.stage!="report" or party.paused or observer or state.pilots[me].life<=0: return
	if not lab.campaign or lab.campaign.wave==landed_wave or tail_epoch>=0 or clearing or defeating: return
	landed_wave = lab.campaign.wave
	var left := party.room.remaining()*.001
	flow.dock.on_course(lab.campaign,flow._last_bearing(),clampf(left-.12,.35,flow.dock.arrival.RETURN))
	flow.dissolve(.13)

func _transition() -> void:
	if state.stage in ["strategy","battle","boss","lobby"]: landed_wave = -1
	# A clear in an individual lane can be announced while the other
	# pilots are still fighting. The return passage owns the team clear.
	if state.stage=="report" and clearing:
		clearing = false
		flow.wave_cue.finish()
	if state.stage!="report" and flow.dock.approaching_room:
		flow.dock.arrival.finish()
		flow.dock.hide()
		flow.dock.approaching_room = false
	bounty_cue.finish()
	# A launch from the dial has no dock model to animate into the field.
	var from_dial := sharing.visible
	sharing.close()
	share_offered = false
	panel_rev = -1
	if port_view: port_view.clear_view()
	next_port_sync = 0
	flow.dock.wing.seat = 0
	party.dock_inbox.clear()
	party.dock_sent.clear()
	party.fittings_sent.clear()
	if state.stage!="dock": party.fittings.clear()
	if state.stage in ["dock","lobby"]: fallen_at.clear()
	flow.builds.close()
	_clear_input()
	_finish_defeat()
	# A combat receipt may arrive before the pilot's final visual packet.
	# Use the opening fraction of the report, never the room's timer, to
	# finish drawing that impact and the zero counter for the spectator.
	tail_epoch = -1
	if live.visible and party.watching>0 and state.stage=="report" and state.report.result=="perfect":
		tail_epoch = serial
		live.finishing = true
		tail_until = clock+(live.delay+90)/1000.0
	last_frame = -1
	serial = state.seq
	party.next_volley = 0
	since = clock
	preview = -1
	pick_sent = false
	sealed = false
	prompt = ""
	focus = ""
	zones.clear()
	# Freeze growth for the entire joint defense, including pilot changes.
	# Unlock before the next draft or dock can grant any permanent rewards.
	if lab.campaign and lab.campaign.cooperative:
		lab.campaign.p.lock_layers = state.stage in ["relay_intro","relay"]
	# Freeze personal results before relay changes, the next pay cycle or
	# a terminal ranking. Never attribute a teammate's work to a spectator.
	if state.stage in ["battle","boss","lobby","strategy"]:
		receipt = null
		clearing = false
		local_done = false
	if state.stage=="end" and state.wave==15 and not state.win:
		receipt = null
		flow.last_report = null
	elif state.stage in ["relay_intro","report","end"] and lab.campaign and lab.campaign.wave==state.wave and not observer:
		if not flow.last_report: flow.capture_stacks()
		receipt = flow.last_report
	if state.stage=="dock":
		receipts = 0
		toast = ""
	# The last ready pilot can launch before the port's one-second lock.
	# Neither path carries a port confirmation into a new battle.
	if state.stage!="relay": confirm_leave = false
	var won: bool = state.stage in ["report","end"] and state.report.get("result","")=="boss_won"
	if won:
		if state.stage=="end" and lab.campaign and lab.campaign.cooperative:
			flow.session.record_team(lab.campaign,state,me)
		_defeat_boss()
		if not observer: receipt = flow.last_report
		if lab.manual and state.stage=="end": flow.wave_cue.clear_field(Msg.pilot_flow_voyage_complete,true,lab.steady)
		party.watching = 0
	elif tail_epoch<0:
		live.reset(0)
		party.watching = 0
	if state.stage=="lobby": return
	if state.stage=="share":
		flow.dock.arrival.finish()
		flow.dock.hide()
		flow.bans.hide()
		flow.comms.cancel()
		lab.waiting = true
		lab.audio.stop_engines()
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		_share_panel()
		lab.audio.notify("ui_discovery" if party.room.current_pick()==me else "ui_clasp")
		return
	if state.stage=="strategy":
		flow.bans.open_team(state)
		lab.waiting = true
		lab.audio.notify("ui_discovery" if party.room.strategy_turn()==me else "ui_clasp")
		return
	if state.stage=="relay_intro":
		if not clearing: flow.dissolve()
		lab.audio.notify("ui_chart")
	if state.stage in Room.PICKS: _announce_pick()
	if state.stage=="report" and tail_epoch<0 and state.report.get("result","") in ["perfect","clear"]:
		lab.audio.notify("upgrade")
	if state.stage=="report": _return_passage()
	elif state.stage=="end" and not clearing and not defeating and tail_epoch<0: flow.dissolve()
	if state.pilots[me].life>0:
		match state.stage:
			"dock": _port()
			"battle","boss": _launch(not from_dial)
			"relay":
				if state.pilot==me: _resume()
	else:
		flow.dock.hide()
		flow.bans.hide()
	if not party.room.playing(me):
		lab.waiting = true
		lab.audio.stop_engines()
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _clear_input() -> void:
	if lab.pilot: lab.pilot.release()
	lab.clear_flight_input()

# Called at the end of a real physics tick, even when that tick ended the
# local battle. Every main hull and every effective boss hit has one origin.
func combat_step(flush := false) -> void:
	if not party or not party.joined() or local_done or not party.room.playing(me): return
	var d: Sector = lab.sector
	var at := Time.get_ticks_msec()
	# The next pilot inherits this snapshot even if we leave between updates.
	var sync_hulls := d.relay and (flush or at-front.last_update>=200)
	var damage := d.shared_damage+(d.boss.part_total if d.boss else 0)
	if d.defeated.is_empty() and not d.finished and not sync_hulls:
		if not damage: return
		if not flush and not (d.boss and d.boss.part_lethal) and not party.volley_due(damage,at): return
	var kills := d.defeated.duplicate()
	var shell := d.boss.phase if d.boss else 0
	var wounds := Front.hulls(d) if d.relay else (d.boss.part_hits if d.boss else {})
	if d.finished or (d.relay and not kills.is_empty()): _transmit(at,true)
	if not party.action("combat",[kills,d.armor<=0,shell,d.shared_damage,wounds]): return
	party.next_volley = 0
	d.shared_damage = 0
	if d.boss: d.boss.clear_hits()
	d.defeated.clear()
	for uid: int in kills: front.sent[uid] = true
	if d.relay:
		front.last_update = at
		if party.room.playing(me): front.sync(d,lab.ship,state)
	if d.finished:
		if not d.relay: receipt = flow.last_report
		if lab.manual and d.armor>0 and not d.boss and state.stage!="report":
			var label := Msg.coop_session_joint_defense_clear if d.relay else Msg.coop_session_lane_clear
			flow.wave_cue.clear_field(label,false,lab.steady)
			clearing = true
		elif not d.boss and state.stage!="report": flow.dissolve()
		local_done = true
		lab.waiting = true
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _progress() -> void:
	if receipts<state.paid.size() and (receipts==0 or clock>toast_until):
		var payment: Dictionary = state.paid[receipts]
		var line := Lex.line("coop_session_cleared_s_group_at_next_port",Lex.english)
		_note(line%[payment.by,payment["for"],payment.value])
		toast_until = clock+1.65
		receipts += 1

func _spectate() -> void:
	if tail_epoch>=0:
		if clock<tail_until:
			_receive(party.watching,tail_epoch)
			return
		tail_epoch = -1
		lab.audio.notify("upgrade")
		live.retire_fire()
		_return_passage()
	var target := 0
	# A downed pilot follows the joint fight. Eliminated pilots choose first.
	var can_follow: bool = observer or state.pilots[me].life>0
	if state.stage=="relay" and can_follow and state.pilot!=me: target = state.pilot
	elif (state.stage=="boss" and can_follow) or (state.stage=="battle" and observer):
		for id: int in state.order:
			if not party.room.playing(id) or id==me: continue
			if target==0 or chosen_camera==id: target = id
	elif state.stage=="dock" and observer and state.pilots[me].life==0:
		for id: int in party.room.active():
			if target==0 or chosen_camera==id: target = id
	if party.watching!=target:
		party.watching = target
		live.reset(0 if state.stage=="dock" else target)
		if port_view: port_view.clear_view()
	if state.stage=="dock": _dock_view(target)
	elif target>0: _receive(target,state.seq)

func publish_port() -> void:
	if not party or not party.joined() or party.paused: return
	party.publish_fittings(lab.campaign)
	if party.dock_viewers.is_empty(): return
	if state.stage!="dock" or state.pilots[me].life<=0 or not lab.campaign or lab.campaign.wave!=state.wave: return
	party.publish_dock(PortView.snapshot(lab.campaign),PortView.market_quotes(lab.campaign))

func _dock_view(target: int) -> void:
	if party.now>=next_port_sync:
		next_port_sync = party.now+200
		publish_port()
	if state.pilots[me].life>0 or not target: return
	if not port_view:
		port_view = PortView.new()
		add_child(port_view)
		port_view.size = Vector2(1920,1080)
		port_view.scale = Vector2.ONE*0.9
	while not party.dock_inbox.is_empty() and Time.get_ticks_msec()>=port_view.choice_until:
		var entry: Array = party.dock_inbox.pop_front()
		if entry[0]==target: port_view.accept(entry[1],state,target)
	port_view.position = offset+Vector2(96,104)
	port_view.visible = port_view.r!=null and not confirm_leave
	if port_view.change and Time.get_ticks_msec()>=port_view.changed_until:
		port_view.change = ""
		port_view.queue_redraw()

func _receive(target: int, epoch: int) -> void:
	live.steady = lab.steady
	live.audio = lab.audio
	var now := Time.get_ticks_msec()
	for packet: PackedByteArray in party.radio.frames.get(target,[]):
		live.accept(packet,epoch,now,size)

func _transmit(at: int, urgent := false) -> void:
	if last_frame==lab.tick or (not urgent and last_frame>=0 and lab.tick-last_frame<Live.PERIOD): return
	var frame := PackedByteArray()
	for k: int in party.viewers:
		if party.viewers[k]!=me or k not in state.pilots: continue
		if frame.is_empty():
			if not party.radio.writable(k,true): continue
			frame = Live.capture(lab,state.seq,at,front.tally(lab.sector,state))
			last_frame = lab.tick
			if frame.is_empty(): return
		party.radio.send(k,frame,true)

# The room can correct its clock between revisions. A ready/leave event can
# also change the crew while the displayed second stays the same.
func _refresh_panel() -> void:
	if state.stage!="dock" and state.stage!="strategy": return
	var second := ceili(party.room.remaining()/1000.0)
	if panel_rev==state.rev and panel_second==second and (party.paused!=0)==reconnecting: return
	panel_rev = state.rev
	panel_second = second
	if state.stage=="dock": flow.dock.queue_redraw()
	else: flow.bans.queue_redraw()

func _process(dt: float) -> void:
	if not visible: return
	clock += dt
	queue_redraw()
	var at := Time.get_ticks_msec()
	if not party:
		directory.poll(at)
		room_page = mini(room_page,last_page())
		_fields(true)
		return
	party.pump(at)
	if party.captain() and party.radio.service and state.stage=="lobby" and not party.closing and party.problem=="" and not party.radio.locked:
		directory.advertise(state,party.radio.port,at)
	elif not directory.tag.is_empty() or directory.listener:
		directory.close()
	if party.closed:
		# The local clear is already recorded, even if the host leaves
		# while this pilot is still comparing builds.
		if not flow.session.incoming_trial.is_empty() and state.get("stage")=="end":
			if defeating: _finish_defeat()
			if flow.clear_pending(): return
		if flow.clearance.visible: return
		_return_title()
		return
	if port_view and (party.problem!="" or party.closing or party.paused or not party.joined()): port_view.hide()
	if party.problem!="" or party.closing or not party.joined():
		if flow.dock.wing.seat: _inspect_wing(0)
		if flow.gate.departing(): flow.gate.finish()
		bounty_cue.finish()
		sharing.close()
		flow.gate.port(-1,lab.steady)
		flow.builds.close()
		flow.approach.finish()
		return
	if serial!=state.seq: _transition()
	elif state.stage=="share": _share_panel()
	_port_clock()
	if flow.gate.departing():
		if party.paused or not party.room.playing(me): flow.gate.finish()
		else: flow.gate.follow_room(party.room.departure_left())
	for id: int in state.order:
		if not state.pilots[id].get("fallen",false): fallen_at.erase(id)
		elif not fallen_at.has(id): fallen_at[id] = clock
	if flow.dock.wing.seat and (party.paused or not state.pilots.has(flow.dock.wing.seat)):
		_inspect_wing(0)
	if party.paused:
		bounty_cue.finish()
		flow.builds.close()
		flow.approach.finish()
	else: flow.approach.follow(party.room)
	if defeating:
		if (clock-since)*1000>=Room.BREAK_MS:
			_finish_defeat()
			flow.dissolve()
		elif distant.visible:
			distant.position = size/2
			distant.advance_fx(dt,Vector2.ZERO)
	if clearing and not flow.wave_cue.clearing:
		clearing = false
		if state.stage=="relay_intro": since = clock
		flow.dissolve()
	if state.stage=="report": _return_passage()
	if state.stage=="relay": relay_left = party.room.remaining()
	_refresh_panel()
	if not party.paused: _return_if_due()
	var flying := party.room.playing(me) and not local_done
	material = lab.instruments.material if flying and not confirm_leave and not party.paused else null
	var pause: bool = party.paused!=0
	if pause!=reconnecting:
		reconnecting = pause
		lab.waiting = pause or not flying
		cover_flight(pause)
	if not pause:
		_progress()
		if flying:
			if state.stage=="relay": front.sync(lab.sector,lab.ship,state)
			if state.stage=="boss": Front.shared(lab.sector,state.core,party.published_hp())
			_transmit(at)
		else: _spectate()
	party.radio.frames.clear()

func _key_at(pos: Vector2) -> String:
	for key: String in zones:
		if zones[key].has_point(pos-offset): return key
	return ""

func awaiting_watch() -> bool:
	return not observer and state.pilots[me].life==0 and (state.stage in ["dock","share"] or state.stage in Room.BATTLES or state.stage in Room.PICKS)

# Several screens reuse "exit". Never carry that selection into a different
# decision, even if two input events arrive before the next canvas redraw.
func _sync_prompt() -> void:
	var next := ""
	if not in_session():
		confirm_leave = false
	elif party.paused:
		confirm_leave = false
		next = "reconnect"
	elif confirm_leave: next = "cancel"
	elif state.stage=="end" and not defeating: next = "exit"
	elif awaiting_watch(): next = "watch"
	if prompt==next: return
	# The reconnect panel owns the mouse release even when the same
	# market reopens. Do not leave a drag or an armed purchase behind it.
	if next=="reconnect" and flow.dock.visible: flow.dock.cancel_pointer()
	prompt = next
	zones.clear()
	focus = "" if next=="reconnect" else next

func _confirm_leave(value: bool) -> void:
	confirm_leave = value
	cover_flight(value)
	_sync_prompt()
	queue_redraw()

func execute(key: String) -> void:
	if key=="" or port_locked(): return
	lab.audio.notify("ui_detent")
	var index := key.get_slice(" ",1).to_int()
	match key.get_slice(" ",0):
		"host": connect_party()
		"join": connect_party(false)
		"room": _join_listing(key.get_slice(" ",1))
		"earlier": _turn_page(-1)
		"later": _turn_page(1)
		"back":
			if not party:
				_return_title()
			elif state.get("stage","lobby")!="lobby":
				# A broken in-flight link owns a campaign and live views. Release
				# them like a normal exit, but keep the user's endpoint and mode.
				var receiving := console.receiving
				_return_title()
				_open_search(receiving)
			else:
				party.close()
				party = null
				serial = -1
				_browse()
		"copy":
			DisplayServer.clipboard_set(party.radio.invite)
			_note(Lex.line("coop_session_ip_and_port_copied",Lex.english))
		"difficulty":
			# A new vote leaves the captain on the same lobby controls.
			if party and party.captain() and party.action("difficulty",[index]): serial = state.seq
		"wing": _inspect_wing(index)
		"ready": toggle_ready()
		"start": party.action("start")
		"share","send_share":
			if not in_session() or state.stage!="share" or serial!=state.seq or prompt!="": return
			if pick_sent or party.paused or party.room.remaining()<=0 or not sharing.visible: return
			if key=="send_share":
				if not sharing.can_confirm() or party.room.current_pick()!=me: return
				var tag := sharing.selected if sharing.can_share else Room.Share.PASS
				pick_sent = party.action("share",[tag])
			else: sharing.choose(index)
		"pick","inspect":
			if not party or not party.joined() or state.stage not in Room.PICKS or serial!=state.seq: return
			if pick_sent or party.paused or party.room.remaining()<=0 or index<0 or index>=state.draft.cards.size(): return
			if preview==index and party.room.current_pick()==me and not state.draft.cards[index].taken:
				pick_sent = party.action("pick",[index])
			else:
				bounty_cue.finish()
				preview = index
				focus = key
		"watch":
			observer = true
			_sync_prompt()
		"switch":
			chosen_camera = index
		"exit": leave()
		"confirm","cancel": _confirm_leave(key=="confirm")
	queue_redraw()

func hands_off() -> bool:
	return confirm_leave or flow.builds.visible

func cover_flight(covered: bool) -> void:
	if not party or not party.joined() or not party.room.playing(me) or local_done: return
	if not automatic: _clear_input()
	lab.threat_layer.layer = 0 if covered else 2
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if automatic or covered else Input.CURSOR_CROSS)

func focused_field() -> LineEdit:
	var editor := get_viewport().gui_get_focus_owner() as LineEdit
	return editor if editor and editor.get_parent()==self else null

func _escape() -> void:
	var field := focused_field()
	if field:
		field.release_focus()
		console.channel(console.receiving)
	elif not party or party.problem!="" or not party.joined():
		execute("back")
	elif party.paused: return
	elif state.stage=="end" and defeating:
		# The end screen is already committed, but its result is still hidden.
		return
	elif state.stage in ["lobby","end"]: leave()
	elif lab.campaign and state.pilots[me].life>0 and not confirm_leave:
		if party.room.playing(me) and not local_done: flow.gate.finish()
		flow.builds.open()
	else:
		_confirm_leave(not confirm_leave)

func can_inspect_wing() -> bool:
	if not in_session() or state.stage!="dock" or serial!=state.seq: return false
	if party.paused or port_locked() or hands_off() or flow.bans.visible or flow.approach.visible: return false
	var dock: Control = flow.dock
	if state.pilots[me].life<=0 or not dock.visible or dock.arrival.visible or dock.approaching_room: return false
	if state.pilots[me].ready: return true
	return not dock.drafting and not dock.modal_open() and dock.part<0 and dock.drag_from<0 and dock.pressed==""

func _inspect_wing(id: int) -> void:
	if id and (not can_inspect_wing() or id==me or not state.pilots.has(id)): return
	var dock: Control = flow.dock
	dock.wing.set_seat(0 if dock.wing.seat==id else id)
	zones.clear()
	focus = ""
	queue_redraw()

# Own the entire gesture while looking at another pilot, including the
# release after closing the view. No inspection can place a local order.
func _wing_input(event: InputEvent,key: Key) -> bool:
	var dock: Control = flow.dock
	var shown: bool = dock.wing.seat!=0
	# The ready list uses the room’s ordinary focus and click dispatch.
	if not shown and (state.pilots[me].ready or not can_inspect_wing()): return false
	if shown and key==KEY_ESCAPE:
		_inspect_wing(0)
		return true
	if event is InputEventMouse:
		cursor = event.position
		var hit := _key_at(cursor)
		var badge := hit.begins_with("wing ")
		if shown or badge or focus.begins_with("wing "): focus = hit
		if shown:
			dock.pointer = cursor-offset
			dock.queue_redraw()
		if event is InputEventMouseButton and event.pressed:
			if badge and event.button_index==MOUSE_BUTTON_LEFT:
				execute(hit)
				return true
			if shown:
				var action: String = dock.key_at(dock.pointer)
				if event.button_index==MOUSE_BUTTON_RIGHT or (action=="wing_back" and event.button_index==MOUSE_BUTTON_LEFT):
					_inspect_wing(0)
				elif event.button_index==MOUSE_BUTTON_LEFT:
					var slot := action.get_slice(" ",1).to_int() if action.begins_with("wing_slot ") else -1
					dock.wing.pinned = slot if dock.wing.pinned!=slot else -1
	if shown and key in [KEY_LEFT,KEY_RIGHT,KEY_TAB] and state.order.size()>2:
		var others: Array = state.order.duplicate()
		others.erase(me)
		_inspect_wing(others[posmod(others.find(dock.wing.seat)+(-1 if key==KEY_LEFT else 1),others.size())])
	return shown

func handle(event: InputEvent) -> bool:
	if port_locked() or (party and (party.closing or party.closed)): return true
	# A local captain may commit a new stage on mouse down. Consume its
	# release and any repeat input until that stage has initialized its UI.
	var in_room := in_session()
	if in_room and serial!=state.seq: return true
	_sync_prompt()
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo: key = event.keycode
	var active := in_room and prompt==""
	if active and state.stage=="strategy":
		flow.bans.handle(event)
		return true
	if active and state.stage=="share":
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			if sharing.can_confirm(): execute("send_share")
			return true
		if key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB]:
			focus = ""
			sharing.cycle(-1 if key in [KEY_LEFT,KEY_UP] else 1)
			return true
	if active and state.stage=="boss" and party.watching and key in [KEY_LEFT,KEY_RIGHT,KEY_TAB]:
		var cameras: Array = state.order.filter(party.room.playing)
		if not cameras.is_empty():
			var step := -1 if key==KEY_LEFT else 1
			chosen_camera = cameras[posmod(cameras.find(party.watching)+step,cameras.size())]
		return true
	if active and state.stage=="dock" and state.pilots[me].life>0:
		if flow.bans.visible:
			flow.bans.handle(event)
			return true
		if _wing_input(event,key): return true
		if not state.pilots[me].ready:
			flow.dock.handle(event)
			return true
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			toggle_ready()
			return true
	if active and port_view and port_view.visible and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var pt: Vector2 = (event.position-port_view.position)/port_view.scale
		if Rect2(Vector2.ZERO,port_view.size).has_point(pt):
			port_view.inspect_at(pt)
			return true
	if key==KEY_ESCAPE:
		_escape()
		return true
	if active and party.room.playing(me) and not local_done: return false
	if prompt!="" and zones.is_empty(): return true
	if party and not in_room and not zones.has("back"): return true
	if not party and console.drag(event): return true
	if event is InputEventMouseMotion:
		if cursor!=event.position:
			cursor = event.position
			var next := _key_at(cursor)
			if next!=focus and next!="" and console.visible: lab.audio.notify("ui_detent",1.15)
			focus = next
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		cursor = event.position
		focus = _key_at(cursor)
		execute(focus)
	elif not party and focused_field(): return true
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and zones.has(focus):
		execute(focus)
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP,KEY_TAB] and not zones.is_empty():
		var step := -1 if key in [KEY_LEFT,KEY_UP] else 1
		var actions := zones.keys()
		if not zones.has(focus): focus = prompt if zones.has(prompt) else actions[0 if step>0 else -1]
		else: focus = actions[posmod(actions.find(focus)+step,actions.size())]
		if not party and focus in ["host","join"]: console.channel(focus=="join")
		elif console.visible: lab.audio.notify("ui_detent",1.06)
	elif key>=KEY_1 and key<=KEY_6:
		for action: String in ["pick","inspect"]:
			var target := "%s %d"%[action,key-KEY_1]
			if zones.has(target): execute(target)
	return true

# The radio, roster, draft and debriefing look through the same optical
# field. Live flight, the strategy panel and the port own their own views.
func project_sky(radio := false) -> void:
	var bridge: Control = flow.bridge
	if sky.field!=maxi(0,bridge.sky_index): sky.configure(bridge,lab.economy)
	var dt := clampf(clock-sky_sample,0.,.08)
	sky_sample = clock
	var look := Vector2.ZERO
	if not lab.steady and cursor.is_finite():
		look = ((cursor-size*.5)/Vector2(960.,540.)).limit_length()
	if radio: sky.clock = bridge.sky_time-dt
	sky.project(dt,look,1.,.0,.0,.33 if radio else (.205 if state.get("stage")=="share" else .136))
	if radio:
		sky.stage.material.set_shader_parameter("centre",Vector2(1527.,1030.))
		sky.stage.material.set_shader_parameter("time_s",bridge.sky_time)
	sky.show()

func _draw() -> void:
	if not visible: return
	if in_session() and serial!=state.seq: return
	_sync_prompt()
	zones.clear()
	art.draw()
	if not art.uses_sky: sky.hide()
