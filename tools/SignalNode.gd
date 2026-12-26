extends Node

# Optional private signaling endpoint. Keep this listener on loopback behind
# a TLS WebSocket reverse proxy. No telemetry, save or battle data is stored.
const Beacon := preload("res://src/coop/Beacon.gd")
const DEFAULT_PORT := 9076
var service := Beacon.new()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var auto_flag := args.find("--autopilot")
	if auto_flag>=0: args.remove_at(auto_flag)
	var port := DEFAULT_PORT
	if args.size()==1 and args[0].length()<=5 and args[0].is_valid_int(): port = args[0].to_int()
	elif not args.is_empty(): port = 0
	if port<1 or port>65535:
		printerr("Usage: -- [port 1..65535] [--autopilot]")
		get_tree().quit(1)
		return
	var protocol := Beacon.AUTO_PROTOCOL if auto_flag>=0 else Beacon.PROTOCOL
	if service.listen(port,protocol,Beacon.CAPACITY,"","127.0.0.1")!=OK:
		printerr("Cannot start the signaling listener on loopback port ",port)
		get_tree().quit(1)
		return
	Engine.max_fps = 90
	print("Aegis Grid signaling ready on loopback port ",port)

func _process(_dt: float) -> void:
	service.poll(Time.get_ticks_msec())

func _exit_tree() -> void:
	service.stop()
