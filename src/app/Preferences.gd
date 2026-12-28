extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")

# Negative codes represent mouse buttons. Keyboard bindings use physical
# positions so that switching the OS input method doesn't stop the ship.
const L := preload("res://src/ui/FlightText.gd")
const ACTIONS := ["move_up","dash","fire","overdrive","roll","freeze","mute","music"]
const FLIGHT_ACTIONS := 4
const DEFAULT := [KEY_W,KEY_SHIFT,-MOUSE_BUTTON_LEFT,KEY_SPACE,KEY_R,KEY_F,KEY_M,KEY_B]
const SIZES := [Vector2i(960,540),Vector2i(1152,648),Vector2i(1280,720),Vector2i(1440,810),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)]
var file := ""
var english := false
var fullscreen := false
var resolution := 2
var last_sky := -1
var steady := false
var economy := false
const FLAGS := ["fullscreen","steady","economy","muted","music_off","captions_off","use_ash"]
var muted := false
var music_off := false
var difficulty := 1
var tutorial_seen := false
const CHANNELS := ["master","music","effects","voice"]
const VOLUMES := [100,100,100,90]
var levels := VOLUMES.duplicate()
var captions_off := false
var use_ash := false
var met_ann := false
var met_ash := false
var keys := DEFAULT.duplicate()

func open(path := "user://settings.cfg",locale := OS.get_locale_language()) -> void:
	file = path
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path) and cfg.load(path)!=OK: cfg.clear()
	var language: Variant = cfg.get_value("display","language","")
	english = language=="en" if language in ["en","zh"] else locale!="zh"
	for field: String in FLAGS:
		var value: Variant = cfg.get_value("preferences",field,false)
		set(field,value is bool and value)
	var level: Variant = cfg.get_value("voyage","difficulty",1)
	difficulty = clampi(level,0,preload("res://src/campaign/Voyage.gd").HARD) if level is int else 1
	met_ann = cfg.get_value("voyage","met_ann",false)==true
	met_ash = cfg.get_value("voyage","met_ash",false)==true
	tutorial_seen = cfg.get_value("voyage","tutorial_seen",false)==true
	var sky: Variant = cfg.get_value("display","last_sky",-1)
	last_sky = sky if sky is int else -1
	var width: Variant = cfg.get_value("display","width",1280)
	resolution = 2
	for i in SIZES.size():
		if width is int and width==SIZES[i].x: resolution = i
	for i in CHANNELS.size():
		var amount: Variant = cfg.get_value("volume",CHANNELS[i],VOLUMES[i])
		levels[i] = clampi(amount,0,100) if amount is int else VOLUMES[i]
	var saved := []
	for i in ACTIONS.size():
		var code: Variant = cfg.get_value("input",ACTIONS[i],DEFAULT[i])
		if not code is int or not allowed(i,code) or code in saved: break
		saved.append(code)
	keys = saved if saved.size()==DEFAULT.size() else DEFAULT.duplicate()

func save() -> bool:
	if file.is_empty(): return true
	var cfg := ConfigFile.new()
	cfg.set_value("display","language","en" if english else "zh")
	cfg.set_value("display","width",SIZES[resolution].x)
	cfg.set_value("display","last_sky",last_sky)
	cfg.set_value("voyage","met_ann",met_ann)
	cfg.set_value("voyage","met_ash",met_ash)
	cfg.set_value("voyage","tutorial_seen",tutorial_seen)
	cfg.set_value("voyage","difficulty",difficulty)
	for field: String in FLAGS:
		cfg.set_value("preferences",field,get(field))
	for i in CHANNELS.size(): cfg.set_value("volume",CHANNELS[i],levels[i])
	for i in ACTIONS.size(): cfg.set_value("input",ACTIONS[i],keys[i])
	return cfg.save(file)==OK

# Defaults cover the options shown on the settings page. Keep the save
# destination, language and voyage progress even when discarding edits.
func draft(defaults := false) -> RefCounted:
	var copy := new()
	copy.file = file
	copy.english = english
	copy.last_sky = last_sky
	copy.tutorial_seen = tutorial_seen
	copy.met_ann = met_ann
	copy.met_ash = met_ash
	copy.difficulty = difficulty
	if not defaults:
		for field: String in FLAGS: copy.set(field,get(field))
		copy.resolution = resolution
		copy.levels = levels.duplicate()
		copy.keys = keys.duplicate()
	return copy

static func allowed(i: int,code: int) -> bool:
	if code<0: return i<FLIGHT_ACTIONS and -code in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]
	if code==KEY_R: return i==4 # Also retry in flight.
	if code in [KEY_T,KEY_V,KEY_C,KEY_G,KEY_U]: return false
	if code in [KEY_SPACE,KEY_SHIFT]: return i<FLIGHT_ACTIONS
	if code>=KEY_0 and code<=KEY_9: return i<FLIGHT_ACTIONS
	return code>=KEY_A and code<=KEY_Z

static func menu_button(event: InputEventJoypadButton) -> Key:
	if not event.is_pressed() or event.is_canceled(): return KEY_NONE
	match event.button_index:
		JOY_BUTTON_A: return KEY_ENTER
		JOY_BUTTON_B: return KEY_ESCAPE
		JOY_BUTTON_X: return KEY_P
		JOY_BUTTON_Y: return KEY_TAB
		JOY_BUTTON_DPAD_UP: return KEY_UP
		JOY_BUTTON_DPAD_DOWN: return KEY_DOWN
		JOY_BUTTON_DPAD_LEFT: return KEY_LEFT
		JOY_BUTTON_DPAD_RIGHT: return KEY_RIGHT
	return KEY_NONE

static func event_code(event: InputEvent) -> int:
	if event is InputEventMouseButton: return -event.button_index
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode else event.keycode
	return 0

static func caption(code: int,en: bool) -> String:
	if code<0:
		match -code:
			MOUSE_BUTTON_LEFT: return Lex.line("preferences_lmb",en)
			MOUSE_BUTTON_RIGHT: return Lex.line("preferences_rmb",en)
			MOUSE_BUTTON_MIDDLE: return Lex.line("preferences_mmb",en)
			MOUSE_BUTTON_XBUTTON1: return Lex.line("preferences_mouse",en)
			MOUSE_BUTTON_XBUTTON2: return Lex.line("preferences_mouse_2",en)
	if code==KEY_SPACE: return Lex.line("preferences_space",en)
	if code==KEY_SHIFT: return Lex.EN.instrument.shift if en else Lex.ZH.instrument.shift
	if OS.has_feature("web") or DisplayServer.get_name()=="headless": return OS.get_keycode_string(code)
	var local := DisplayServer.keyboard_get_keycode_from_physical(code as Key)
	return OS.get_keycode_string(local if local else code)

func matches(action: String,event: InputEvent) -> bool:
	return event_code(event)==keys[ACTIONS.find(action)]

# A physical control may produce a reserved letter on another keyboard layout.
func flight_binding(event: InputEventKey) -> bool:
	var index := keys.find(event_code(event))
	return index>=0 and index<FLIGHT_ACTIONS

func apply_controls() -> void:
	var labels := {}
	for i in ACTIONS.size():
		var action: String = ACTIONS[i]
		var code: int = keys[i]
		labels[action] = caption(code,english)
		if action not in ["move_up","dash","fire"]: continue
		Input.action_release(action)
		InputMap.action_erase_events(action)
		if code<0:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = -code as MouseButton
			InputMap.action_add_event(action,mouse)
		else:
			var key := InputEventKey.new()
			key.physical_keycode = code as Key
			InputMap.action_add_event(action,key)
	L.bindings = labels

func native_resolution(web := OS.has_feature("web")) -> bool:
	return fullscreen or web

static func usable(window: Window) -> Rect2i:
	if DisplayServer.get_name()=="headless": return Rect2i(0,0,1920,1080)
	var work := DisplayServer.screen_get_usable_rect(window.current_screen)
	if work.size.x<1 or work.size.y<1: return Rect2i(0,0,1920,1080)
	return work

static func max_index(area: Vector2i) -> int:
	for i in range(SIZES.size()-1,-1,-1):
		if (area.x>=SIZES[i].x+16 and area.y>=SIZES[i].y+48): return i
	return 0

func apply_window(window: Window) -> void:
	if OS.has_feature("web") or DisplayServer.get_name()=="headless" or window.is_embedded(): return
	var work := usable(window)
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	resolution = mini(resolution,max_index(work.size))
	var width := mini(SIZES[resolution].x,mini(work.size.x-16,floori((work.size.y-48)*16.0/9)))
	window.size = Vector2i(16,9)*maxi(1,floori(width/16.0))
	window.position = work.position+(work.size-window.size)/2+Vector2i(0,12)
