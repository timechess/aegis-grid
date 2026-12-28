extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")

const UI := preload("StarChart.gd")
const Prefs := preload("res://src/app/Preferences.gd")
const MINT := UI.MINT
const GOLD := UI.GOLD
const DIM := UI.DIM
const WHITE := UI.WHITE
const ICE := Color("8bcfe5")
const ACTIONS := [
	"settings_thrust","settings_dash_boost","practice_readout_fire","effect_text_overdrive",
	"settings_reroll_shop","settings_freeze_shop","settings_mute_all_audio","settings_mute_music_only",
]
const FIELDS := [
	"settings_language","settings_display_mode","settings_window_size","settings_motion","settings_graphics",
	"settings_master","settings_music","settings_effects","settings_ann","settings_subtitles","settings_assistant",
]
const GRAPHICS := 4
const MASTER := 5
const MUSIC := 6
const EFFECTS := 7
const VOICE := EFFECTS+1
const CAPTIONS := VOICE+1
const ASSISTANT := CAPTIONS+1
const BIND := ASSISTANT+1
const RESET := BIND+8
const CANCEL := RESET+1
const APPLY := RESET+2
const Port := preload("PortConsole.gd")
var shell := Port.new()
var flow: Control
var edit: Prefs
var focus := 0
var capture := KeyCapture.new()
var dragging := -1
var error := ""
var limit := 2
var web := OS.has_feature("web")
var origin: Vector2:
	get: return (size-Vector2(1920,1080))*0.5

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

# The rotary console and the in-flight panel edit one preference model.
static func audio_option(i: int, d: Prefs) -> String:
	if i==ASSISTANT: return Lex.line("ash_name" if d.use_ash else "ann_name",d.english)
	return Lex.line("settings_subtitles_off" if d.captions_off else "settings_subtitles_on",d.english)

# Both editors listen for a single physical key. Shift is the only
# bindable modifier, so defer it until release and discard combinations.
class KeyCapture:
	enum Change { IGNORED, CANCELLED, RESERVED, CONFLICT, ASSIGNED }
	var action := -1:
		set(value):
			action = value
			_shift_only = false
	var conflict := -1
	var _shift_only := false

	func handle(event: InputEvent, draft: Prefs) -> Change:
		if not (event is InputEventKey or event is InputEventMouseButton) or event.is_echo():
			return Change.IGNORED
		var code := Prefs.event_code(event)
		var modified: bool = event.ctrl_pressed or event.alt_pressed or event.meta_pressed
		if code==KEY_SHIFT:
			if event.is_pressed():
				_shift_only = not modified
				return Change.IGNORED
			if not _shift_only: return Change.IGNORED
			_shift_only = false
		elif not event.is_pressed():
			return Change.IGNORED
		elif _shift_only or event.shift_pressed:
			_shift_only = false
			return Change.IGNORED
		if modified or code in [KEY_CTRL,KEY_ALT,KEY_META]: return Change.IGNORED
		if code==KEY_ESCAPE:
			action = -1
			return Change.CANCELLED
		if not Prefs.allowed(action,code): return Change.RESERVED
		conflict = draft.keys.find(code)
		if conflict>=0 and conflict!=action: return Change.CONFLICT
		draft.keys[action] = code
		action = -1
		return Change.ASSIGNED

static func ignore_shortcut(event: InputEvent) -> bool:
	return event is InputEventKey and (event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed)

static func snapshot(lab: Node,window: Window,defaults := false) -> Prefs:
	var current: Prefs = lab.preferences.draft(defaults)
	if not defaults:
		current.muted = lab.audio.muted
		current.music_off = not lab.audio.music_enabled
		current.steady = lab.steady
		current.economy = lab.economy
	if OS.has_feature("web"):
		if not defaults: current.fullscreen = window.mode==Window.MODE_FULLSCREEN
	else:
		current.resolution = mini(current.resolution,Prefs.max_index(Prefs.usable(window).size))
	return current

static func commit_preferences(lab: Node,window: Window,next: Prefs) -> bool:
	if not next.save(): return false
	if OS.has_feature("web") and next.fullscreen!=(window.mode==Window.MODE_FULLSCREEN):
		window.mode = Window.MODE_FULLSCREEN if next.fullscreen else Window.MODE_WINDOWED
	lab.apply_preferences(next)
	return true

func open() -> void:
	edit = snapshot(flow.lab,get_window())
	if not web: limit = Prefs.max_index(Prefs.usable(get_window()).size)
	focus = 0
	capture.action = -1
	dragging = -1
	error = ""
	flow.gate.finish()
	flow.bridge.cover()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	show()
	flow.lab.audio.notify("ui_page")
	queue_redraw()

func finish(commit: bool) -> void:
	if commit:
		if not commit_preferences(flow.lab,get_window(),edit):
			error = Lex.line("settings_could_not_save_settings_check_write_2",edit.english)
			queue_redraw()
			return
	else:
		flow.lab.preview_mix(flow.lab.preferences)
		flow.lab.preferences.apply_controls()
	hide()
	flow.last_mouse = flow.get_local_mouse_position()
	if flow.lab.menu: flow.bridge.activate()
	flow.option_focus = -1
	flow.lab.block_click = Input.is_action_pressed("fire")
	flow.lab.audio.notify("ui_clasp",1.08 if commit else 0.94)
	flow.builds.queue_redraw()
	flow.queue_redraw()

func rect(i: int) -> Rect2:
	if web and i<MASTER: return Rect2(282,295+62*(i if i<2 else i-1),622,54)
	if i<MASTER: return Rect2(282,292+50*i,622,47)
	if i<BIND: return Rect2(282,586+43*(i-MASTER),622,41)
	if i<RESET: return Rect2(1024,302+66*(i-BIND),612,59)
	return Rect2([282,1122,1360][i-RESET],882,[235,215,276][i-RESET],66)

func hit(p: Vector2) -> int:
	for i in APPLY+1:
		if rect(i).has_point(p) and not (i==2 and edit.native_resolution(web)): return i
	return -1

func knob(i: int) -> Rect2:
	return Rect2(rect(i).position+Vector2(194,0),Vector2(314,rect(i).size.y))

func volume(i: int,amount: int) -> void:
	edit.levels[i-MASTER] = clampi(amount,0,100)
	if i==MASTER: edit.muted = false
	if i==MUSIC: edit.music_off = false
	flow.lab.preview_mix(edit)
	queue_redraw()

func drag(p: Vector2) -> void:
	var track := knob(dragging)
	volume(dragging,roundi(100*(p.x-track.position.x)/track.size.x))

func adjust(i: int,direction: int) -> void:
	if i==2 and edit.native_resolution(web): return
	error = ""
	match i:
		0: edit.english = not edit.english
		1: edit.fullscreen = not edit.fullscreen
		2: edit.resolution = posmod(edit.resolution+direction,limit+1)
		3: edit.steady = not edit.steady
		GRAPHICS: edit.economy = not edit.economy
		CAPTIONS: edit.captions_off = not edit.captions_off
		ASSISTANT: edit.use_ash = not edit.use_ash
		MASTER,MUSIC,EFFECTS,VOICE: volume(i,edit.levels[i-MASTER]+direction*5)
	flow.lab.audio.notify("ui_detent",1.05 if direction>0 else 0.95)
	queue_redraw()

func choose(i: int) -> void:
	error = ""
	if i==APPLY or i==CANCEL:
		finish(i==APPLY)
		return
	if i==RESET:
		edit = edit.draft(true)
		edit.resolution = mini(limit,edit.resolution)
		flow.lab.preview_mix(edit)
	elif i>=BIND:
		dragging = -1
		capture.action = i-BIND
	elif i in [MASTER,MUSIC]:
		if i==MASTER: edit.muted = not edit.muted
		else: edit.music_off = not edit.music_off
		flow.lab.preview_mix(edit)
	else:
		adjust(i,1)
		return
	flow.lab.audio.notify("ui_clasp")
	queue_redraw()

func bind_event(event: InputEvent) -> void:
	var result := capture.handle(event,edit)
	if result==KeyCapture.Change.IGNORED: return
	error = ""
	match result:
		KeyCapture.Change.RESERVED:
			error = Lex.line("settings_reserved_input_try_another_key",edit.english)
		KeyCapture.Change.CONFLICT:
			var other := Lex.line(ACTIONS[capture.conflict],edit.english)
			error = Lex.line("settings_already_bound_to",edit.english)%other
		KeyCapture.Change.ASSIGNED:
			flow.lab.audio.notify("ui_clasp",1.08)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if capture.action>=0:
		bind_event(event)
		return
	if event is InputEventMouseMotion:
		var p: Vector2 = event.position-origin
		if dragging>=0: drag(p)
		else:
			var over := hit(p)
			if over>=0 and focus!=over:
				focus = over
				queue_redraw()
		return
	if not (event is InputEventKey or event is InputEventMouseButton): return
	if not event.is_pressed():
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and dragging>=0:
			dragging = -1
			flow.lab.audio.notify("ui_clasp")
		return
	if ignore_shortcut(event): return
	if event is InputEventKey:
		var key: Key = event.keycode
		match key:
			KEY_ESCAPE: finish(false)
			KEY_TAB,KEY_DOWN,KEY_UP:
				dragging = -1
				var step := -1 if key==KEY_UP or (key==KEY_TAB and event.shift_pressed) else 1
				focus = posmod(focus+step,APPLY+1)
				if focus==2 and edit.native_resolution(web): focus += step
			KEY_LEFT,KEY_RIGHT:
				var step := -1 if key==KEY_LEFT else 1
				if focus<BIND: adjust(focus,step)
				elif focus<RESET: focus = focus-BIND
				else: focus = RESET+posmod(focus-RESET+step,3)
				if focus==2 and edit.native_resolution(web): focus = 1
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: choose(focus)
		queue_redraw()
		return
	var point: Vector2 = event.position-origin
	var i := hit(point)
	if i<0: return
	focus = i
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if i<BIND: adjust(i,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		if i>=MASTER and i<=VOICE and point.x>=knob(i).position.x-14:
			dragging = i
			drag(point)
		elif i<MASTER: adjust(i,-1 if point.x<rect(i).position.x+314 else 1)
		else: choose(i)
	queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		dragging = -1
		capture.action = -1
		error = ""
		queue_redraw()

func label(p: Vector2,s: String,pt: int,ink: Color,w := -1.0,a := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Port.Type.display() if pt>=27 else Port.Type.body()
	draw_string(face,p,s,a,w,UI.L.fitted(face,s,w,pt) if w>0 else pt,ink)

func section(at: Vector2,s: String,end: float,tone: Color) -> void:
	UI.flare(self,at-Vector2(0,9),10,tone)
	label(at+Vector2(26,0),s,25,tone)
	var start := at+Vector2(Port.Type.body().get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+48,-9)
	draw_line(start,Vector2(end,start.y),Color(tone,0.28),1.5,true)
	for j in 3:
		var p := Vector2(end-j*8,start.y)
		draw_line(p+Vector2(-3,6),p+Vector2(3,-6),Color(tone,0.7-j*0.17),2,true)

func _draw() -> void:
	if not edit: return
	shell.c = self
	UI.sky(self,size)
	draw_set_transform(origin)
	var panel := Rect2(210,96,1500,900)
	UI.console(self,panel,126,GOLD)
	var emblem := Vector2(317,173)
	draw_arc(emblem,36,0.42,TAU-0.42,48,ICE,1.6,true)
	for j in 12:
		var d := Vector2.from_angle(j*TAU/12)
		draw_line(emblem+38*d,emblem+(46 if j%3==0 else 42)*d,Color(ICE,0.65),2,true)
	UI.sliders(self,emblem,MINT)
	label(Vector2(390,191),Lex.line("menu_settings",edit.english),52,WHITE)
	label(Vector2(1196,183),Lex.legend("logotype"),22,DIM,440,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(960,262),Vector2(960,821),UI.LINE,1.6)
	UI.flare(self,Vector2(960,540),9,ICE)
	section(Vector2(295,277),Lex.line("settings_display",edit.english),900,ICE)
	section(Vector2(295,575),Lex.line("settings_audio",edit.english),900,ICE)
	section(Vector2(1036,277),Lex.line("settings_controls",edit.english),1634,GOLD)
	var res: Vector2i = Prefs.SIZES[edit.resolution]
	var values := [Lex.line("settings_english",edit.english),Lex.line("settings_fullscreen",edit.english) if edit.fullscreen else Lex.line("settings_windowed",edit.english),
		Lex.line("settings_native",edit.english) if edit.fullscreen else "%d × %d"%[res.x,res.y],Lex.line("settings_reduced",edit.english) if edit.steady else Lex.line("settings_full",edit.english),
		Lex.line("settings_performance",edit.english) if edit.economy else Lex.line("settings_full_detail",edit.english)]
	if web and not edit.fullscreen: values[1] = Lex.line("settings_in_page",edit.english)
	for i in RESET:
		if web and i==2: continue
		var b := rect(i)
		var p := b.position
		var lit := focus==i
		var active := i>=BIND and capture.action==i-BIND
		var tone := GOLD if active else MINT
		UI.row(self,b,tone,active,lit)
		var disabled := i==2 and edit.fullscreen
		var name := Lex.line(FIELDS[i] if i<BIND else ACTIONS[i-BIND],edit.english)
		var mid_y := b.size.y*.5
		label(p+Vector2(18,mid_y+8),name,23,Color("607b91") if disabled else (WHITE if lit else DIM),163 if i>=MASTER and i<=VOICE else 270)
		if i<MASTER or i in [CAPTIONS,ASSISTANT]:
			if not disabled:
				for side: int in [-1,1]:
					var mid := p+Vector2(438+side*152,mid_y)
					draw_polyline(PackedVector2Array([mid+Vector2(-side*7,-8),mid,mid+Vector2(-side*7,8)]),MINT if lit else DIM,2.2,true)
			var value: String = values[i] if i<MASTER else audio_option(i,edit)
			label(p+Vector2(312,mid_y+8),value,24,Color("607b91") if disabled else (MINT if lit else WHITE),252,HORIZONTAL_ALIGNMENT_CENTER)
		elif i<BIND:
			var muted := (i==MASTER and edit.muted) or (i==MUSIC and edit.music_off)
			var ink := GOLD if muted else (DIM if edit.muted else MINT)
			var amount: int = edit.levels[i-MASTER]
			var track := knob(i)
			var a := track.position+Vector2(0,mid_y)
			var f := a+Vector2(track.size.x*amount/100,0)
			draw_line(a,a+Vector2(track.size.x,0),Color("354961"),5,true)
			draw_line(a,f,Color(ink,0.8),4,true)
			for j in 11:
				var tick := a+Vector2(j*track.size.x/10,0)
				draw_line(tick-Vector2(0,7),tick+Vector2(0,7),Color(ink,0.46 if tick.x<=f.x else 0.16),1.4,true)
			UI.glow(self,f,Vector2(23,23),Color(ink,0.46))
			UI.flare(self,f,12,ink)
			label(p+Vector2(522,mid_y+8),Lex.line("settings_off",edit.english) if muted else "%d%%"%amount,22,ink,84,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			var cap := Rect2(p+Vector2(374,8),Vector2(222,43))
			shell.key(cap,tone,active,lit)
			var caption := Lex.line("settings_press_a_key",edit.english) if active else Prefs.caption(edit.keys[i-BIND],edit.english)
			label(cap.position+Vector2(33,28),caption,22,tone if lit else WHITE,cap.size.x-53,HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(282,852),Vector2(1636,852),UI.LINE,1.5)
	for i in range(RESET,APPLY+1):
		var b := rect(i)
		var name: String = [Lex.line("settings_defaults",edit.english),Lex.line("relay_console_cancel",edit.english),Lex.line("settings_apply",edit.english)][i-RESET]
		shell.command(b,name,i==APPLY,focus==i,DIM)
	var hint := error
	if hint=="" and capture.action>=0:
		hint = Lex.line("settings_listening",edit.english)
	if hint=="" and focus==GRAPHICS: hint = Lex.line("settings_lighter_scenery_and_effects_all_warnings",edit.english)
	if hint=="" and focus in [VOICE,CAPTIONS]: hint = Lex.line("settings_voice_hint",edit.english)
	if hint=="" and focus==MASTER: hint = Lex.line("settings_click_master_to_mute_or_restore",edit.english)
	if hint=="" and focus==MUSIC: hint = Lex.line("settings_click_music_to_toggle_the_score",edit.english)
	label(Vector2(549,923),hint,20,GOLD if error!="" else DIM,550,HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
