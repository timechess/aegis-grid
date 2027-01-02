extends Node
const DIR:="res://assets/bridge/bank/"
const LIST:=["step","down","seat","back","slide","scan","tune","deny","link","dock","shutdown","thrust","pass","lock","iris"]
var clips:Dictionary={}
var pool:Array[AudioStreamPlayer]=[]
var cursor:=0
var clock:=0.
var recent:Dictionary={}
var serial:=0
var muted:=false
func _ready() -> void:
	if DisplayServer.get_name()=="headless":return
	for name_:String in LIST:
		var file:=DIR+name_+".wav"
		clips[name_]=load(file) as AudioStreamWAV
	for j in 14:
		var channel:=AudioStreamPlayer.new()
		channel.bus = &"Effects"
		add_child(channel)
		pool.append(channel)
func play(key:String,volume:=0.,pitch:=1.) -> void:
	if muted or pool.is_empty():return
	var cooldown:float={"step":.071,"down":.057,"tune":.069,"slide":.165,"scan":.12,"lock":.081,"iris":.18}.get(key,.035)
	var gap:=clock-float(recent.get(key,-100))
	if gap>=0. and gap<cooldown:return
	recent[key]=clock
	if key in ["step","tune","scan","down"]:
		pitch*=[1.0,1.032,.974,1.013,.982][serial%5]
		serial+=1
	var channel:=pool[cursor]
	cursor=(cursor+1)%pool.size()
	channel.stream=clips[key]
	channel.volume_db=volume
	channel.pitch_scale=pitch
	channel.play()

func stop_passage() -> void:
	for channel in pool:
		if channel.playing and channel.stream in [clips.thrust,clips.pass]:
			channel.stop()

func silence() -> void:
	for channel in pool:
		channel.stop()
