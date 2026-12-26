extends RefCounted

# Never deserialize objects, scenes or resources. Only primitive records leave
# the process. Bound both the compressed packet and its decoded size.
const MAX_RAW := 98304
const MAX_EVENT := 49152
const MAX_VIEW := 24576
const HEADER := 4

static func pack(event: Array, view := false) -> PackedByteArray:
	var packed := PackedByteArray()
	if event.is_empty(): return packed
	var raw := var_to_bytes(event)
	if raw.is_empty() or raw.size()>MAX_RAW: return packed
	var data := raw.compress(FileAccess.COMPRESSION_ZSTD if view else FileAccess.COMPRESSION_FASTLZ)
	if data.is_empty() or data.size()+HEADER>(MAX_VIEW if view else MAX_EVENT): return packed
	packed.resize(HEADER)
	packed.encode_u32(0,raw.size())
	packed.append_array(data)
	return packed

# Validate primitive leaves directly. Only collections recurse, keeping
# the same depth and size limits for control messages and spectator frames.
static func plain(v: Variant, depth := 0) -> bool:
	if depth>10: return false
	if v is int or v is bool or v is String: return true
	if v is float: return is_finite(v)
	if v is Vector2: return v.is_finite()
	if v is Array:
		var items: Array = v
		if items.size()>512: return false
		for item: Variant in items:
			if not plain(item,depth+1): return false
		return true
	if v is Dictionary:
		var entries: Dictionary = v
		if entries.size()>256: return false
		for key: Variant in entries:
			if (key is not int and key is not String) or not plain(entries[key],depth+1): return false
		return true
	return v==null or v is PackedByteArray

static func unpack(packet: PackedByteArray, view := false) -> Array:
	if packet.size()<=HEADER or packet.size()>(MAX_VIEW if view else MAX_EVENT): return []
	var length := packet.decode_u32(0)
	if length<=0 or length>MAX_RAW: return []
	var raw := packet.slice(HEADER).decompress(length,FileAccess.COMPRESSION_ZSTD if view else FileAccess.COMPRESSION_FASTLZ)
	if raw.size()!=length: return []
	var message: Variant = bytes_to_var(raw)
	if not message is Array or message.size()<1 or not plain(message): return []
	return message
