extends Control

# One speaker, independent of the effect pool and the music side-chain.
# Reserve only the next relevant line. Stale alarms are never replayed.
const Bank: Dictionary = preload("res://assets/audio/ann/bank.json").data
const English: Dictionary = preload("res://assets/i18n/ann_en.json").data
const Chinese: Dictionary = preload("res://assets/i18n/ann_zh_CN.json").data
const AshBank: Dictionary = preload("res://assets/audio/ash/bank.json").data
const AshEnglish: Dictionary = preload("res://assets/i18n/ash_en.json").data
const AshChinese: Dictionary = preload("res://assets/i18n/ash_zh_CN.json").data
const Text := preload("res://src/ui/FlightText.gd")
const Faces := preload("res://src/ui/bridge/Type.gd")
const DIR := "res://assets/audio/ann/"
# All lines share one silence window, including cut-off cockpit stories.
const HARD_GAP := 8.
const INTRO := 3
const NOTICE := 4
const CAUTION := 5
const DRAIN := 6
const DANGER := 7
const OUTCOME := 8
const IDLE := 1

var output := AudioStreamPlayer.new()
var simulate := DisplayServer.get_name()=="headless"
var enabled := false
var warm := false
var ash := false
var bank: Dictionary:
	get: return AshBank if ash else Bank
var captions := true
var audible := true
var active := ""
var timer := 0.
var played := 0.
var next := ""
var next_scope := ""
var next_priority := 0
var start_at := 0.
var expires := 0.
var last_at := -100.
var quiet_until := 0.
var last_was_idle := false
var last: Dictionary = {}
var recent: Dictionary = {}
var rng := RandomNumberGenerator.new()
var caption_y := 1005.
var line_index := -1
var caption := ""
var alpha := 0.
var audible_start := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	output.bus = &"Voice"
	add_child(output)
	rng.randomize()
	hide()

static func file(id: String, use_ash := false) -> String:
	if use_ash: return "res://assets/audio/ash/"+String(AshBank[id].get("clip",id))+".mp3"
	return DIR+id+(".ogg" if Bank[id].has("ogg") else ".mp3")

func reset_channel() -> void:
	next = ""
	_end()

func dismiss_idle() -> void:
	# Closing a menu can cut a story. Only _end decides when the assistant may speak again.
	if next_priority==IDLE: next = ""
	if not last_was_idle: return
	if active!="": _end()
	last_was_idle = false

func _end() -> void:
	if active!="": quiet_until = timer+HARD_GAP
	output.stop()
	output.stream = null
	audible_start = false
	active = ""
	line_index = -1
	caption = ""
	hide()

func variant(event: String, count: int, first := 1) -> int:
	if count<=1: return first
	var prior: int = last.get(event,0)
	var roll := rng.randi_range(first,first+count-1-int(prior>=first and prior<first+count))
	return roll+int(prior>=first and prior<=roll)

func available() -> bool:
	return enabled and (audible or captions) and active=="" and timer>=quiet_until

func line_id(event: String, number: int) -> String:
	return event+("_warm_" if warm else "_sys_")+str(number)

func reserve(event: String, number: int, rank: int, context: String, delay: float, ttl: float, cooldown := 0.) -> bool:
	return reserve_line(line_id(event,number),rank,context,delay,ttl,cooldown)

func reserve_line(key: String, rank: int, context: String, delay: float, ttl: float, cooldown := 0.) -> bool:
	if not available() or not bank.has(key): return false
	if next!="" and rank<=next_priority: return false
	var event := key.get_slice("_warm_" if warm else "_sys_",0)
	if float(recent.get(event,-1000.))+cooldown>timer: return false
	next = key
	next_scope = context
	next_priority = rank
	start_at = timer+delay
	expires = start_at+ttl
	return true

func _start() -> void:
	active = next
	next = ""
	last_was_idle = next_priority==IDLE
	var separator := "_warm_" if warm else "_sys_"
	var group := active.get_slice(separator,0)
	last[group] = active.get_slice(separator,1).to_int()
	recent[group] = timer
	last_at = timer
	played = 0.
	line_index = -1
	if audible: _play_audio()

func _play_audio() -> void:
	audible_start = true
	if simulate: return
	output.stream = load(file(active,ash)) as AudioStream
	output.volume_db = bank[active].gain_db
	output.play(played)

func mix(delta: float) -> void:
	timer += delta
	if next!="" and timer>expires: next = ""
	if next!="" and timer>=start_at:
		if available(): _start()
		else: next = ""
	if active=="": return
	var data: Dictionary = bank[active]
	var length: float = data.length
	# If a caption-only line is unmuted, join its timeline without replaying it.
	if audible and not audible_start and played<length: _play_audio()
	# The audio device is authoritative when available. A muted line still
	# has a timeline so captions remain usable with the voice bus at zero.
	if not simulate and audible_start:
		if output.playing:
			played = maxf(played,output.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency())
		else:
			played = maxf(played+delta,length)
	else:
		played += delta
	if played>=maxf(1.48,length) or (not audible and not captions):
		_end()
		return
	if not captions:
		hide()
		return
	var part := 0
	for t: float in data.get("cuts",[]):
		if played>=t: part += 1
	line_index = part
	var lines := (AshEnglish if Text.english else AshChinese) if ash else (English if Text.english else Chinese)
	caption = lines[active][part]
	visible = true
	alpha = minf(1.,played/.06)*clampf((maxf(1.48,length)-played)/.12,0.,1.)
	queue_redraw()

func _draw() -> void:
	if caption.is_empty(): return
	var face := Faces.body()
	var width := minf(size.x-88.,1254.)
	var pt := Text.fitted(face,caption,width-121.,29)
	var span := face.get_string_size(caption,0,-1,pt).x
	var p := ((size-Vector2(1920,1080))*.5+Vector2(960.-(span+114.)*.5,caption_y-27)).round()
	var band := Rect2(p,Vector2(span+114.,54.))
	draw_rect(band,Color(.009,.032,.056,.91*alpha))
	var ice := Color(.45,.86,1.,alpha)
	draw_line(p+Vector2(1,10),p+Vector2(1,44),ice,2.)
	draw_string(Faces.display(),p+Vector2(7,36),Text.msg("ash_name" if ash else "ann_name"),HORIZONTAL_ALIGNMENT_CENTER,66,22,ice)
	draw_line(p+Vector2(74,15),p+Vector2(74,39),Color(ice,alpha*.37))
	draw_string(face,p+Vector2(92,27+pt*.33),caption,0,-1,pt,Color(.95,.99,1.,alpha))
