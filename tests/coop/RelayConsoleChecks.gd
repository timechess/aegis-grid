extends SceneTree

# DirectoryCheck covers UDP/WebRTC. Here feed the same announcements into
# the real panel and exercise Game's input router without opening sockets.
const Game := preload("res://src/app/Game.gd")
const Session := preload("res://src/coop/CoopSession.gd")
const Radio := Session.RelayConsole
const Driver := preload("res://tests/presentation/BridgeDriver.gd")

class Offline extends "res://src/coop/LanDirectory.gd":
	func browse() -> void: close()

class Connected extends "res://src/coop/Party.gd":
	func ready_links() -> bool: return joined()

var lab := Game.new()
var ui: Session
var faults := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,what: String) -> void:
	checks += 1
	if ok: return
	faults += 1
	push_error(what)

func refresh() -> void:
	# Headless SceneTrees do not receive _draw callbacks.
	ui.zones.clear()
	ui.console.present()
	for action: String in ui.zones:
		var b: Rect2 = ui.zones[action]
		check(ui._key_at(b.get_center()+ui.offset)==action,"Hit test: "+action)

func click(at: Vector2,button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at+ui.offset
	event.button_index = button
	for down: bool in [true,false]:
		event.pressed = down
		lab._input(event)

func enter(auto_flight: bool) -> bool:
	if not Driver.path(lab,["launch","multi","m2" if auto_flight else "m0"]) or not ui.visible:
		check(false,"Bridge to LAN")
		return false
	ui.set_process(false)
	refresh()
	check(not lab.flow.bridge.visible and not lab.flow.modes.visible,"No menu underneath LAN")
	check(ui.automatic==auto_flight and ui.console.scene=="search","Selected protocol")
	check(ui.zones.has("join") and ui.zones.has("host"),"Both endpoints accessible")
	return true

func search() -> void:
	ui.input_ip.grab_focus()
	check(ui.console.receiving,"Focus IP field")
	ui.input_ip.text_changed.emit("127.0.0.1:65535")
	check(ui.input_ip.text=="127.0.0.1" and ui.join_port.text=="65535","Pasted endpoint")
	click(Radio.TX.get_center())
	check(not ui.console.receiving and not ui.input_ip.has_focus(),"TX releases native editor")
	click(Radio.RX.get_center())
	check(ui.console.receiving and ui.focus=="join","RX selects join")
	ui.join_port.text = "999"
	click(Radio.JOIN.get_center())
	check(not ui.party and ui.join_port.has_focus(),"Invalid port keeps editor open")
	for i in 5:
		var data := ui.directory.prefix+"%016x|1|16001|%d|2|星轨"%[i,4 if i==0 else 2]
		ui.directory.receive(data.to_utf8_buffer(),"127.0.0.1",Time.get_ticks_msec())
	refresh()
	check("room %016x"%0 not in ui.zones and "room %016x"%1 in ui.zones,"Full rooms blocked")
	click(Radio.NEXT.get_center())
	refresh()
	check(ui.room_page==1 and "room %016x"%4 in ui.zones and "later" not in ui.zones,"Next page")
	click(Radio.HUB,MOUSE_BUTTON_WHEEL_UP)
	refresh()
	check(ui.room_page==0 and "earlier" not in ui.zones,"Previous page")
	ui._fields(false)
	ui.party = Session.Party.new()
	ui.party.problem = "listen"
	refresh()
	check(ui.zones.keys()==["back"] and ui.console.scene=="link","No stale controls on error")
	click(Radio.JOIN.get_center())
	refresh()
	check(not ui.party and ui.join_port.visible and ui.input_ip.text=="127.0.0.1","Restore endpoint")

func crew() -> void:
	ui._fields(false)
	ui.party = Connected.new()
	ui.party.self_id = 1
	ui.party.radio.invite = "127.0.0.1:12345"
	var room := ui.party.room
	room.create("console",1,"星轨",71,ui.automatic)
	room.add(2,"Rigel")
	ui._transition()
	refresh()
	check(ui.console.scene=="seats" and "start" not in ui.zones and "copy" in ui.zones,"Wait for both seats")
	var comms := lab.flow.comms
	comms._process(0)
	click(comms.button().get_center())
	check(comms.picking,"Crew comms hit area")
	Driver.key(lab,KEY_ESCAPE)
	check(not comms.picking and ui.visible,"Dismiss comms without leaving")
	Driver.key(lab,KEY_T)
	check(comms.picking,"Crew comms shortcut")
	Driver.key(lab,KEY_ESCAPE)
	check("difficulty 0" in ui.zones and "difficulty 2" in ui.zones and "difficulty 3" not in ui.zones,"Three host levels in both modes")
	click(ui.console._level(0).get_center())
	check(room.s.difficulty==Game.Run.Voyage.EASY,"Difficulty selector")
	click(ui.console._level(2).get_center())
	ui.party.self_id = 2
	refresh()
	check("difficulty 2" not in ui.zones and "start" not in ui.zones,"Guest permissions")
	ui.party.self_id = 1
	refresh()
	click(ui.console._ready_key(true).get_center())
	check(room.s.pilots[1].ready,"Host ready")
	room.apply(2,room.s.seq,1,"ready",[true])
	refresh()
	check("start" in ui.zones and ui.console.locks.size()==2,"Both seats locked")
	click(ui.console._start_key().get_center())
	ui._transition()
	refresh()
	check(not ui.console.visible and ui.zones.is_empty(),"No lobby controls during draft")
	check(room.s.stage=="strategy" and lab.flow.bans.visible,"Launch into team selection")

func run() -> void:
	lab.steady = true
	lab.preferences.tutorial_seen = true
	lab.preferences.muted = true
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.audio.muted = true
	ui = lab.flow.coop
	ui.directory = Offline.new()
	for auto_flight: bool in [false,true]:
		if not enter(auto_flight): break
		if not auto_flight: search()
		crew()
		ui._return_title()
		check(lab.flow.bridge.visible and not lab.flow.modes.visible and not ui.visible,"Back to bridge")
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	print("RelayConsole checks: ",checks," failures: ",faults)
	quit(0 if faults==0 else 1)
