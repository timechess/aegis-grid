extends Control

# One speaker, independent of the effect pool and the music side-chain.
# Reserve only the next relevant line. Stale alarms are never replayed.
const Bank: Dictionary = preload("res://assets/audio/ann/bank.json").data
const English: Dictionary = preload("res://assets/i18n/ann_en.json").data
const Chinese: Dictionary = preload("res://assets/i18n/ann_zh_CN.json").data
const Text := preload("res://src/ui/FlightText.gd")
const Faces := preload("res://src/ui/bridge/Type.gd")
const DIR := "res://assets/audio/ann/"
# No line can bypass this interval, including a terminal alarm. Closing a
# screen or cutting a line short starts the same interval as a natural end.
const HARD_GAP := 8.
const FADE := .105
const INTRO := 3
const NOTICE := 4
const CAUTION := 5
const DANGER := 6
const OUTCOME := 7
const IDLE := 1

var output := AudioStreamPlayer.new()
var simulate := DisplayServer.get_name()=="headless"
var enabled := false
var warm := false
var captions := true
var audible := true
var active := ""
var scope := ""
var timer := 0.
var played := 0.
var fading := 0.
var next := ""
var next_scope := ""
var next_priority := 0
var start_at := 0.
var expires := 0.
var last_at := -100.
var quiet_until := 0.
var last: Dictionary = {}
var recent: Dictionary = {}
var rng := RandomNumberGenerator.new()
var caption_y := 1005.
var line_index := -1
var caption := ""
var alpha := 0.
var gain := 0.
var audible_start := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	output.bus = &"Voice"
	add_child(output)
	rng.randomize()
	hide()

static func file(id: String) -> String:
	return DIR+id+(".ogg" if Bank[id].has("ogg") else ".mp3")

func reset_channel() -> void:
	next = ""
	_end()

func _end() -> void:
	if active!="": quiet_until = timer+HARD_GAP
	output.stop()
	output.stream = null
	active = ""
	scope = ""
	fading = 0.
	line_index = -1
	caption = ""
	hide()

func fade_out() -> void:
	if active!="" and fading==0.: fading = FADE

func variant(event: String, count: int, first := 1) -> int:
	if count<=1: return first
	var prior: int = last.get(event,0)
	var roll := rng.randi_range(first,first+count-1-int(prior>=first and prior<first+count))
	return roll+int(prior>=first and prior<=roll)

func available() -> bool:
	return enabled and (audible or captions) and active=="" and timer>=quiet_until

func reserve(event: String, number: int, rank: int, context: String, delay: float, ttl: float, cooldown := 0.) -> bool:
	if not available(): return false
	var key := event+("_warm_" if warm else "_sys_")+str(number)
	if next!="" and rank<=next_priority: return false
	if float(recent.get(event,-1000.))+cooldown>timer: return false
	next = key
	next_scope = context
	next_priority = rank
	start_at = timer+delay
	expires = start_at+ttl
	return true

func _start() -> void:
	active = next
	scope = next_scope
	next = ""
	var group := active.get_slice("_warm_" if warm else "_sys_",0)
	last[group] = active.right(1).to_int()
	recent[group] = timer
	last_at = timer
	played = 0.
	gain = Bank[active].gain_db
	line_index = -1
	audible_start = audible
	if audible and not simulate:
		output.stream = load(file(active)) as AudioStream
		output.volume_db = gain
		output.play()

func mix(delta: float) -> void:
	timer += delta
	if next!="" and timer>expires: next = ""
	if next!="" and timer>=start_at:
		if available(): _start()
		else: next = ""
	if active=="": return
	var data: Dictionary = Bank[active]
	var length: float = data.length
	if fading>0.:
		fading -= delta
		if fading<=0.:
			_end()
			return
		output.volume_db = gain+linear_to_db(maxf(.001,fading/FADE))
	played += delta
	# The audio device is authoritative when available. A muted line still
	# has a timeline so captions remain usable with the voice bus at zero.
	if not simulate and audible_start:
		if output.playing:
			played = maxf(0.,output.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency())
		else:
			played = maxf(played,length)
	if played>=maxf(1.48,length) or (not audible and not captions):
		_end()
		return
	if not captions:
		hide()
		return
	var part := 0
	for t: float in data.get("cuts",[]):
		if played>=t: part += 1
	if part!=line_index:
		line_index = part
		caption = (English if Text.english else Chinese)[active][part]
	visible = true
	alpha = minf(1.,played/.06)*clampf((maxf(1.48,length)-played)/.12,0.,1.)
	if fading>0.: alpha *= fading/FADE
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
	draw_string(Faces.display(),p+Vector2(7,36),Text.msg("ann_name"),HORIZONTAL_ALIGNMENT_CENTER,66,22,ice)
	draw_line(p+Vector2(74,15),p+Vector2(74,39),Color(ice,alpha*.37))
	draw_string(face,p+Vector2(92,27+pt*.33),caption,0,-1,pt,Color(.95,.99,1.,alpha))
