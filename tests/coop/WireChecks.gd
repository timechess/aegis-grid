extends "res://tests/fixtures/TestTree.gd"

const Wire := preload("res://src/coop/Wire.gd")

func records() -> void:
	var sample := [null,true,3,2.5,"",Vector2.ONE,PackedByteArray(),[],{1:"pilot","slot":{}}]
	for view: bool in [false,true]:
		check(Wire.unpack(Wire.pack(sample,view),view)==sample,"empty nested fields remain legal")
	check(Wire.pack([]).is_empty(),"an empty top-level event has no receiver")
	for invalid: Variant in [INF,NAN,Vector2(0,INF),Color.RED,Vector2i.ONE,{1.5:0},PackedInt32Array([1])]:
		check(not Wire.plain([{"nested":invalid}]),"unexpected field type or nonfinite value")
	var nested := [true]
	for i in 9: nested = [nested]
	check(Wire.plain(nested) and not Wire.plain([nested]),"nested records have a depth limit")
	var items := []
	items.resize(512)
	var entries := {}
	for i in 256: entries[i] = i
	check(Wire.plain(items) and Wire.plain(entries),"exact collection limits are allowed")
	items.append(0)
	entries[256] = 0
	check(not Wire.plain(items) and not Wire.plain(entries),"overlong arrays and dictionaries are rejected")

func size_limits() -> void:
	var payload := PackedByteArray()
	payload.resize(Wire.MAX_RAW-var_to_bytes([payload]).size())
	for view: bool in [false,true]:
		check(Wire.unpack(Wire.pack([payload],view),view)==[payload],"a compressible record at the decoded limit remains readable")
	payload.append(0)
	check(Wire.pack([payload]).is_empty(),"limit raw data even when it compresses well")
	# Uniform noise fits the decoded budget but can exceed the channel budget.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5402
	payload.resize(65536)
	for i in range(0,payload.size(),4): payload.encode_u32(i,rng.randi())
	var medium := [payload.slice(0,32768)]
	check(Wire.unpack(Wire.pack(medium))==medium,"the reliable channel has room for a larger event")
	check(Wire.pack(medium,true).is_empty(),"a view too large for the radio fails during encoding")
	check(Wire.pack([payload]).is_empty(),"a control event too large for the radio fails during encoding")

func _initialize() -> void:
	records()
	size_limits()
	finish_suite()
