extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")

const UI := preload("port/OpticalDesk.gd")
const Prefs := preload("res://src/app/Preferences.gd")
const GOLD := UI.GOLD
const DIM := UI.DIM
const WHITE := UI.WHITE
const ICE := UI.ICE
const DIAL := Vector2(960,503)
const START := .74*PI
const SPAN := 1.52*PI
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
var glass := UI.new()
var model := preload("res://src/render/Starfighter.gd").new()
var rotary_drag := false
var needle := 0.
var selected := 0
var pulse := 0.
var flow: Control
var edit: Prefs
var focus := 0:
	set(next):
		if focus==next: return
		focus = next
		# Input may run after _process. Keep the instrument on the same
		# field even when reduced motion suppresses the next redraw.
		if next>=0 and next<RESET:
			selected = next
			pulse = 1. if edit and edit.steady else 0.
		queue_redraw()
var capture := KeyCapture.new()
var dragging := -1
var error := ""
var limit := 2
var web := OS.has_feature("web")
var origin: Vector2:
	get: return (size-Vector2(1920,1080))*0.5

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	glass.mount(self)
	model.showroom = true
	var surface := ShaderMaterial.new()
	surface.shader = preload("bridge/hull.gdshader")
	surface.set_shader_parameter("schematic",.85)
	model.material = surface
	add_child(model)
	model.set_process(false)
	model.hide()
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
	needle = 0. if edit.muted else edit.levels[0]*.01
	pulse = 1. if edit.steady else 0.
	rotary_drag = false
	capture.action = -1
	dragging = -1
	error = ""
	flow.gate.finish()
	flow.bridge.cover()
	glass.begin(flow.bridge,edit.steady,edit.economy)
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

func _process(delta: float) -> void:
	if not visible or not edit: return
	glass.steady = edit.steady
	glass.advance(delta)
	if edit.steady: return
	pulse = minf(1.,pulse+delta*5.)
	if selected>=MASTER and selected<=VOICE:
		needle = lerpf(needle,_gain(selected),1.-exp(-delta*27.))

func _gain(i: int) -> float:
	return 0. if silent(i) else float(edit.levels[i-MASTER])*.01

func rect(i: int) -> Rect2:
	if i<MASTER:
		var j := i-1 if web and i>2 else i
		var y := 182.+j*(77. if web else 60.)
		return Rect2(72.+pow((y-401.)/32.,2.),y,622.,57.)
	if i<BIND:
		var y := 542.+60.*(i-MASTER)
		return Rect2(72.+pow((y-521.)/47.,2.),y,622.,57.)
	if i<RESET:
		var y := 210.+83.*(i-BIND)
		return Rect2(1230.-pow((y-498.)/42.,2.),y,614.,72.)
	return Rect2([102,1250,1500][i-RESET],924,[255,216,298][i-RESET],83)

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

func is_dial(p: Vector2) -> bool:
	return focus>=MASTER and focus<=VOICE and p.distance_to(DIAL)<=222.

func silent(i: int) -> bool:
	return edit.muted or (i==MUSIC and edit.music_off)

func drag(p: Vector2) -> void:
	if rotary_drag:
		var pos := fposmod((p-DIAL).angle()-START,TAU)
		# The gap below the arc is not a jump from full volume to mute.
		if pos>SPAN: pos = SPAN if edit.levels[dragging-MASTER]>50 else 0.
		volume(dragging,roundi(pos*100./SPAN))
		return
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
			if over>=0: focus = over
		return
	if not (event is InputEventKey or event is InputEventMouseButton): return
	if not event.is_pressed():
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and dragging>=0:
			dragging = -1
			flow.lab.audio.notify("ui_clasp")
		return
	if ignore_shortcut(event): return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		if dragging<0: finish(false)
		return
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
	if is_dial(point):
		if event.button_index==MOUSE_BUTTON_LEFT:
			if point.distance_to(DIAL)<138.:
				if focus in [MASTER,MUSIC]: choose(focus)
				return
			rotary_drag = true
			dragging = focus
			drag(point)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			adjust(focus,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		return
	var i := hit(point)
	if i<0: return
	focus = i
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if i<BIND: adjust(i,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		if i>=MASTER and i<=VOICE and point.x>=knob(i).position.x-14:
			rotary_drag = false
			dragging = i
			drag(point)
		elif i<MASTER or i in [CAPTIONS,ASSISTANT]: adjust(i,-1 if point.x<rect(i).position.x+312 else 1)
		else: choose(i)
	queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		dragging = -1
		capture.action = -1
		error = ""
		queue_redraw()

# The draft may be in a different language from the current flight.
# Use its catalogue directly until Apply commits the locale.
func wording(id: String) -> String:
	return Lex.line(id,edit.english)

func label(p: Vector2,s: String,pt: int,ink: Color,w: float,a := UI.LEFT,heading := false) -> void:
	var face := UI.Face.body()
	if heading: face = glass.english if edit.english else UI.Face.legend(s)
	elif pt>=27: face = UI.Face.display()
	if heading and edit.english: s = s.to_upper()
	draw_string(face,p.round(),s,a,w,UI.L.fitted(face,s,w,pt),glass.fade(ink))

func field(i: int) -> String:
	return wording(FIELDS[i] if i<BIND else ACTIONS[i-BIND])

func reading(i: int) -> String:
	match i:
		0: return wording("settings_english")
		1: return wording("settings_fullscreen" if edit.fullscreen else ("settings_in_page" if web else "settings_windowed"))
		2:
			var res: Vector2i = Prefs.SIZES[edit.resolution]
			return wording("settings_native") if edit.native_resolution(web) else "%d × %d"%[res.x,res.y]
		3: return wording("settings_reduced" if edit.steady else "settings_full")
		GRAPHICS: return wording("settings_performance" if edit.economy else "settings_full_detail")
		CAPTIONS,ASSISTANT: return audio_option(i,edit)
	if i>=BIND:
		return wording("settings_press_a_key") if capture.action==i-BIND else Prefs.caption(edit.keys[i-BIND],edit.english)
	return wording("settings_off") if silent(i) else "%d%%"%edit.levels[i-MASTER]

func _draw() -> void:
	if not edit: return
	glass.screen()
	label(Vector2(103,103),wording("menu_settings"),53,WHITE,568.,UI.LEFT,true)
	for i: int in [0,MASTER,BIND]:
		var p := rect(i).position+Vector2(17.,-15.)
		var id := "settings_display" if i==0 else ("settings_audio" if i==MASTER else "settings_controls")
		label(p,wording(id),29,ICE,310.,UI.LEFT,true)
		for n in 2:
			var tip := p+Vector2(-25.+7.*n,1.)
			glass.line(tip,tip+Vector2(6,-18),Color(ICE,.55+.4*n),2.1)
	glass.alpha = glass.reveal(.045)
	_instrument()
	for i in RESET:
		if web and i==2: continue
		glass.alpha = glass.reveal(.009*(i if i<BIND else i-BIND))
		_control(i)
	glass.alpha = glass.reveal(.09)
	for i in range(RESET,APPLY+1):
		var b := rect(i)
		var lit := focus==i
		var p := b.get_center()
		var msg := wording(["settings_defaults","relay_console_cancel","settings_apply"][i-RESET])
		if i==APPLY:
			var tip := p+Vector2(94.,0.)
			glass.nav_mark(tip,"apply",WHITE if lit else ICE,40.,lit)
			glass.arc(tip,32.,-.9,3.95,ICE if lit else Color(ICE,.66),1.8)
			glass.spark(tip+Vector2.from_angle(3.95)*32.,ICE,.85)
			if lit: glass.halo(tip,69,69,Color(ICE,.25))
			label(p+Vector2(-143.,12.),msg,35,WHITE,182.,UI.RIGHT,true)
		else:
			var tip := p-Vector2(b.size.x*.5-21.,0.)
			if i==CANCEL:
				glass.nav_mark(tip,"back",ICE if lit else DIM,37.,lit)
			else:
				glass.nav_mark(tip,"reset",ICE if lit else DIM,37.,lit)
			label(tip+Vector2(35.,9.),msg,26,WHITE if lit else UI.PALE,b.size.x-57.)
			if lit: glass.beam(tip+Vector2(32,25),b.end-Vector2(0,16),1.7,ICE,Color(ICE,0.))
	if not error.is_empty(): label(Vector2(362,974),error,22,GOLD,872.,UI.MID)
	glass.alpha = 1.
	draw_set_transform(Vector2.ZERO)

func _control(i: int) -> void:
	var b := rect(i)
	var base := b.position+Vector2(0.,b.size.y*.5)
	var lit := focus==i
	var off := i==2 and edit.native_resolution(web)
	var active := i>=BIND and capture.action==i-BIND
	var tone := GOLD if active else ICE
	var c := Color(UI.SOFT,.55) if off else (WHITE if lit else UI.PALE)
	var marker := base+Vector2(b.size.x-12. if i<BIND else 13.,0.)
	if lit:
		var direction := Vector2.LEFT if i<BIND else Vector2.RIGHT
		glass.beam(marker,marker+direction*560.,b.size.y*.87,Color(tone,.123),Color(tone,0.))
		glass.beam(marker+Vector2(0.,22.),marker+Vector2(0.,22.)+direction*529.,1.45,Color(tone,.76),Color(tone,0.))
		glass.spark(marker,tone,.91)
		var ray := (marker-DIAL).normalized()
		glass.beam(marker-11.*direction,DIAL+ray*235.,1.5,Color(tone,.72),Color(tone,.04))
	elif i>=BIND:
		glass.arc(marker,4.4,0.,TAU,Color(ICE,.67))
	if i>=BIND:
		label(base+Vector2(42,9),field(i),26,c,316.)
		label(base+Vector2(364,9),reading(i),26,tone if lit else WHITE,229.,UI.RIGHT)
		return
	var gain := i>=MASTER and i<=VOICE
	label(base+Vector2(16,9),field(i),25,c,166. if gain else 262.)
	if not gain:
		if not off:
			for side: int in [-1,1]:
				var pivot := base+Vector2(429+side*139,0)
				glass.nav_mark(pivot,"step",ICE if lit else UI.SOFT,18.,lit,side<0)
		label(base+Vector2(305.,9.),reading(i),25,tone if lit else c,248.,UI.MID)
		return
	var muted := (i==MASTER and edit.muted) or (i==MUSIC and edit.music_off)
	var ink := GOLD if muted else (UI.SOFT if edit.muted else ICE)
	var amount: int = edit.levels[i-MASTER]
	var track := knob(i)
	var a := track.get_center()-Vector2(track.size.x*.5,0.)
	for k in 40:
		var p := a+Vector2(k*track.size.x/40.,7.)
		glass.line(p,p+Vector2(2.,-14.),ink if k*2.5<amount and not muted else Color(ICE,.19),3.4)
	if lit: glass.spark(a+Vector2(track.size.x*amount*.01,0.),ink,.74)
	label(base+Vector2(512.,8.),wording("settings_off") if muted else "%d%%"%amount,23,ink,72.,UI.RIGHT)

func _instrument() -> void:
	var i := selected
	var listening := capture.action>=0
	var tone := GOLD if listening else ICE
	var gain := i>=MASTER and i<=VOICE
	var p := DIAL
	var rot := -.63+.068*glass.time+.17*(1.-pulse)
	glass.sight(p,226.,tone,rot)
	var show_ship := i>=BIND or i in [3,GRAPHICS,ASSISTANT]
	model.visible = show_ship
	if show_ship:
		var bank := .68 if i==BIND+1 else (.31 if i in [BIND,BIND+2] else 0.)
		var fold := .77 if i==BIND+1 else .14
		model.position = origin+p-Vector2(0,36.)
		model.scale = Vector2.ONE*2.57
		model.rotation = bank if edit.steady else bank+.086*sin(glass.time*.8)-.28*(1.-pulse)
		model.modulate = Color(WHITE,glass.alpha)
		model.overdrive = i==BIND+3
		model.material.set_shader_parameter("focus",.41+.59*pulse)
		model.set_preview(glass.time,fold+.11*sin(glass.time*1.4))
	if gain:
		_volume_lens(i)
	else:
		if i==0:
			var globe := p-Vector2(0,40)
			glass.arc(globe,103,0.,TAU,ICE,1.7)
			for j in 8:
				var angle := fposmod(glass.time*.18+j*PI*.125,PI)
				var path := PackedVector2Array()
				for k in 51:
					var a := k*PI/50.
					path.append(globe+Vector2(cos(angle)*sin(a),cos(a)).rotated(.33)*103.)
				draw_polyline(path,glass.fade(ICE,.32),1.45,true)
			for j in range(-2,3):
				var half := Vector2.RIGHT.rotated(.33)*sqrt(10609.-j*j*900.)
				var center := globe+Vector2.DOWN.rotated(.33)*j*30.
				glass.line(center-half,center+half,Color(ICE,.38))
		elif i in [1,2,CAPTIONS]:
			for x: int in [-1,1]:
				for y: int in [-1,1]:
					var corner := p+Vector2(x*140,y*78-39)
					glass.trace(corner,[Vector2(-x*43,0),Vector2.ZERO,Vector2(0,-y*25)],ICE,2.3)
			if i==CAPTIONS:
				glass.seal(p-Vector2(0,40),"receipt",WHITE)
			else:
				var resolution := Vector2i(get_window().size) if edit.native_resolution(web) else Prefs.SIZES[edit.resolution] as Vector2i
				glass.num(p-Vector2(125,25),"%d × %d"%[resolution.x,resolution.y],38,250.,WHITE,UI.MID)
		var value := wording("settings_listening") if listening else reading(i)
		label(p+Vector2(-174,139),value,33,GOLD if listening else WHITE,348.,UI.MID)
	label(p+Vector2(-279,316),field(i),35,WHITE,558.,UI.MID,true)

func _volume_lens(i: int) -> void:
	var reading_now := _gain(i) if edit.steady else needle
	var v := START+SPAN*reading_now
	var muted := silent(i)
	var hue := GOLD if muted else ICE
	glass.arc(DIAL,192.,START,START+SPAN,Color(hue,.2),5.)
	glass.arc(DIAL,192.,START,v,hue,3.7)
	glass.arc(DIAL,184.,maxf(START,v-.42),v,Color(hue,.23),8.)
	for j in 101:
		var n := Vector2.from_angle(START+j*SPAN/100.)
		glass.line(DIAL+n*201.,DIAL+n*(215. if j%10==0 else 207.),WHITE if j*.01<=reading_now else Color(hue,.34))
	var tip := DIAL+Vector2.from_angle(v)*192.
	glass.spark(tip,WHITE,1.3)
	if muted:
		label(DIAL+Vector2(-154,2),wording("settings_off"),52,GOLD,308.,UI.MID,true)
	else:
		glass.num(DIAL+Vector2(-136,2),str(edit.levels[i-MASTER]),104,272.,WHITE,UI.MID)
		glass.num(DIAL+Vector2(94,1),"%",29,45.,ICE)
	var phase := glass.time*2.6
	for lane in 3:
		var wave := PackedVector2Array()
		for j in 145:
			var k := j/144.
			var a := phase+.26*lane
			var h := sin(k*PI)*reading_now*(20.*sin(24.*k+a)+13.*cos(39.*k-a)+6.*sin(58.*k+2.*a))
			wave.append(DIAL+Vector2((k-.5)*294.,63.+h))
		draw_polyline(wave,glass.fade(hue,.93-lane*.34),1.5,true)
	var bus := Lex.legend(["master","music","effects","voice"][i-MASTER])
	glass.num(DIAL+Vector2(-91.,169.),bus,19,182.,UI.PALE,UI.MID)
