extends RefCounted

static func types_of(obj: Object, names: Array) -> Dictionary:
	var types := {}
	for key: String in names: types[key] = typeof(obj.get(key))
	return types

static func matches(data: Variant, types: Dictionary) -> bool:
	if data is not Dictionary: return false
	for key: String in types:
		var value: Variant = data.get(key)
		if typeof(value)!=types[key]: return false
		if value is float and not is_finite(value): return false
	return true

# Copy an explicit list of plain values, preserving typed arrays on restore.
static func capture(obj: Object, names: Array) -> Dictionary:
	var d := {}
	for key: String in names: d[key] = obj.get(key)
	return d.duplicate(true)

static func restore(obj: Object, data: Dictionary, names: Array) -> void:
	for key: String in names:
		var source: Variant = data[key]
		var destination: Variant = obj.get(key)
		if destination is Array: destination.assign(source)
		else: obj.set(key,source)
