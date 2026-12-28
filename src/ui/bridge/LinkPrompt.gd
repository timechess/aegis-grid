extends Control

# The diagnostic clock is stopped while this terminal owns input. Its own
# animation clock is real time, including after fast forwarding through POST.
const Art := preload("art.gd")
const Pref := preload("res://src/app/Preferences.gd")
const L := Art.Language
const PAUSE := 6.63
const SETTLE := .24
enum HoldSource { NONE, SPACE, POINTER, PAD }

var mono := Art.latin(Art.MONOSPACE,550)
var awaiting := false
var answer := -1
var cursor := -1
var pressed := -1
var held := HoldSource.NONE
var held_for := 0.
var time := 0.
var steady := false
var spot := Vector2.ZERO
var pointing := false

func _ready() -> void:
	size = Vector2(1920,1080)
	mouse_filter = MOUSE_FILTER_IGNORE
	get_window().focus_exited.connect(release)
	get_window().mouse_exited.connect(leave)
	hide()

func begin(reduced: bool) -> void:
	release()
	steady = reduced
	answer = -1
	awaiting = false
	cursor = -1
	pointing = false
	time = 0.
	hide()

func ask() -> void:
	awaiting = true
	time = 0.
	pressed = -1
	show()
	queue_redraw()

func leave() -> void:
	if held==HoldSource.POINTER: release()
	if pointing:
		pointing = false
		cursor = -1
		pressed = -1
		queue_redraw()

func release() -> void:
	if pointing: cursor = -1
	held = HoldSource.NONE
	held_for = 0.
	pressed = -1
	pointing = false
	visible = awaiting
	queue_redraw()

func advance(delta: float) -> float:
	if awaiting:
		time += delta
		if not steady or time<.5: queue_redraw()
		return 0.
	if held==HoldSource.NONE: return delta
	held_for += delta
	visible = held_for>.16
	if visible: queue_redraw()
	return delta*(1.+6.*smoothstep(.24,.54,held_for))

const OPTIONS := ["boot_system","boot_warm","boot_ash_system","boot_ash_warm"]

func row(i: int) -> Rect2:
	return Rect2(300+690*(i>>1),493+101*(i%2),630,86)

func _hover() -> int:
	for i in OPTIONS.size():
		if row(i).has_point(spot): return i
	return -1

func _button(e: InputEvent) -> HoldSource:
	if e is InputEventKey and (e.keycode==KEY_SPACE or e.physical_keycode==KEY_SPACE): return HoldSource.SPACE
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT: return HoldSource.POINTER
	if e is InputEventJoypadButton and e.button_index==JOY_BUTTON_A: return HoldSource.PAD
	return HoldSource.NONE

func choose(i: int) -> void:
	if i<0: return
	answer = i
	awaiting = false
	release()

func handle(e: InputEvent) -> void:
	if e.is_echo(): return
	var b := _button(e)
	if b==HoldSource.POINTER and e.is_canceled():
		leave()
		return
	# The control which accelerated the boot cannot also answer the question.
	if held!=HoldSource.NONE:
		if b==held and not e.is_pressed(): release()
		return
	if not awaiting:
		if b!=HoldSource.NONE and e.is_pressed(): held = b
		return
	if e is InputEventMouse:
		spot = e.position
		pointing = true
		cursor = _hover()
		if b==HoldSource.POINTER:
			if e.is_pressed():
				pressed = cursor if time>=SETTLE else -1
			else:
				if cursor==pressed: choose(cursor)
				pressed = -1
		queue_redraw()
		return
	if not e.is_pressed() or time<SETTLE: return
	pointing = false
	pressed = -1
	var key := KEY_NONE
	if e is InputEventKey: key = e.keycode if e.keycode!=KEY_NONE else e.physical_keycode
	if e is InputEventJoypadButton: key = Pref.menu_button(e)
	match key:
		KEY_1,KEY_KP_1: choose(0)
		KEY_2,KEY_KP_2: choose(1)
		KEY_3,KEY_KP_3: choose(2)
		KEY_4,KEY_KP_4: choose(3)
		KEY_UP: cursor = 1 if cursor<0 else cursor^1
		KEY_DOWN: cursor = 0 if cursor<0 else cursor^1
		KEY_LEFT: cursor = 0 if cursor<0 else cursor^2
		KEY_RIGHT: cursor = 2 if cursor<0 else cursor^2
		KEY_TAB: cursor = (cursor+1)%OPTIONS.size()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: choose(cursor)
	queue_redraw()

func _draw() -> void:
	if not awaiting:
		var extent := 66.*smoothstep(.16,.54,held_for)
		draw_line(Vector2(960-extent,984),Vector2(960+extent,984),Color(Art.Ice,.7),2.)
		return
	var a := 1. if steady else smoothstep(0.,.22,time)
	var face: Font = mono if L.english else Art.Faces.display()
	var title := L.msg("boot_expectation")
	var em := L.fitted(face,title,914,36 if L.english else 44)
	var pt := Vector2(321,356)
	var width := face.get_string_size(title,0,-1,em).x
	draw_string(face,pt,title,0,-1,em,Color(Art.Pale,a))
	var blink := .76 if steady else .65+.35*cos(time*5.1)
	draw_rect(Rect2(pt.x+width+12,pt.y-4,18,4),Color(Art.Ice,a*blink))
	for j in 2:
		var p := row(j*2).position+Vector2(21,-34)
		var name_ := L.msg("boot_ann" if j==0 else "boot_ash")
		var head: Font = mono if L.english else Art.Faces.display()
		var pt_ := 24 if L.english else 30
		var w := head.get_string_size(name_,0,-1,pt_).x
		draw_string(head,p,name_,0,-1,pt_,Color(Art.Lit,a))
		draw_line(p+Vector2(w+24,-8),p+Vector2(588,-8),Color(Art.Line,.82*a),1.)
	for i in OPTIONS.size():
		var r := row(i)
		var k := 1. if steady else smoothstep(.08+.075*(i%2),.29+.075*(i%2),time)
		var hot := i==cursor
		var ink := Art.Frost if hot else Color("b5d6e4")
		var tint := Color(Art.Ice,k*(1. if hot else .56))
		var p := r.position+Vector2(21,54+roundf(7.*(1.-k)))
		if hot:
			draw_rect(r,Color(Art.Ice,.15 if pressed==i else .069))
			draw_line(r.position+Vector2(0,9),r.position+Vector2(0,r.size.y-9),tint,3.)
		draw_string(mono,p,"%02d"%(i+1),0,-1,27,tint)
		draw_line(p+Vector2(68,-25),p+Vector2(68,4),Color(tint,k*.45),1.5)
		var line := L.msg(OPTIONS[i])
		var body: Font = mono if L.english else Art.Faces.body()
		var size_ := L.fitted(body,line,506,24 if L.english else 30)
		draw_string(body,p+Vector2(95,1),line,0,-1,size_,Color(ink,k))
	if pointing:
		var arrow := PackedVector2Array([spot,spot+Vector2(0,22),spot+Vector2(6,15),spot+Vector2(15,15),spot])
		draw_colored_polygon(arrow,Art.Ink)
		draw_polyline(arrow,Art.Ice,1.6,true)
