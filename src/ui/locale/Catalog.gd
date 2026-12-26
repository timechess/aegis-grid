extends RefCounted

# Match the same identifiers in each language. Reading the JSON resources as
# constants keeps preloaded ship tables, shared records and the roster immutable.
const ZH: Dictionary = preload("res://assets/i18n/zh_CN.json").data
const EN: Dictionary = preload("res://assets/i18n/en.json").data

static var english := false

static func line(id: String, english: bool) -> String:
	return EN.messages[id] if english else ZH.messages[id]

static func legend(id: String) -> String:
	return EN.instrument[id] if english else ZH.instrument[id]

# Some labels also occur in persisted receipts. Resolve those by their legacy
# source value once, without using localized strings as gameplay identifiers.
static func receipt_index() -> Dictionary:
	var index := {ZH.messages.standard: EN.messages.standard}
	for id: String in ZH.messages:
		var zh: String = ZH.messages[id]
		if not index.has(zh): index[zh] = EN.messages[id]
	for id: String in ZH.modules:
		index[ZH.modules[id].name] = EN.modules[id].name
	return index

static func module_index() -> Dictionary:
	var entries := {}
	for code: String in EN.modules:
		var item: Dictionary = EN.modules[code]
		entries[int(code.substr(1))] = [item.name,item.normal,item.elite,item.note,item.story]
	return entries
