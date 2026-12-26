extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")

# The optical drum follows printed tiers. The certificate has no printed
# faction, so it gets a separate plate after the last tier and never appears
# in a filtered list. The shop owns the list of badges it may actually roll.
const Run := preload("res://src/campaign/DockRun.gd")
const Modules := preload("res://src/build/Modules.gd")
const L := preload("res://src/ui/FlightText.gd")
const Text := preload("res://src/ui/EffectText.gd")
const FX := preload("res://src/ui/PactEffects.gd")
const Best := preload("res://src/ui/archive/Bestiary.gd")
const FactionMethods := preload("res://src/ui/BanPanel.gd").METHODS
const SIZE := 8
const WIDTH := 568.0
const HEIGHT := 396.0
const TEXT_GAP := 24.0

var by_faction: Array[Array] = []
var targets: Array[String] = []
var transfer_pool := Run.new().transfer_pool()
var _terms := {}

func has_terms(id: int) -> bool:
	if not _terms.has(id): _terms[id] = not Text.terms(Modules.DATA[id]).is_empty()
	return _terms[id]

func prepare(all: Array) -> void:
	all.erase(Run.TRANSFER)
	all.sort_custom(func(a: int, b: int) -> bool:
		var low: int = Modules.DATA[a].tier
		var high: int = Modules.DATA[b].tier
		return a<b if low==high else low<high)
	by_faction.clear()
	for i in Run.P.NAMES.size(): by_faction.append([])
	for id: int in all:
		for t: int in Modules.DATA[id].tags: by_faction[t].append(id)
	all.append(Run.TRANSFER)
	targets.clear()
	for group: String in Best.SECTIONS:
		for key in group: targets.append(key)

static func has_certificate(list: Array) -> bool:
	return not list.is_empty() and list.back() is int and list.back()==Run.TRANSFER

static func pages(list: Array) -> int:
	var separate := int(has_certificate(list))
	return (list.size()-separate+SIZE-1)/SIZE+separate

static func block(list: Array, index: int) -> int:
	return pages(list)-1 if has_certificate(list) and index==list.size()-1 else index/SIZE

static func first(list: Array, sheet: int) -> int:
	return mini(sheet*SIZE,list.size()-1)

static func count(list: Array, start: int) -> int:
	if has_certificate(list) and start==list.size()-1: return 1
	return mini(SIZE,list.size()-start-int(has_certificate(list)))

static func module_file(id: int, terms: bool) -> Array:
	var entry: Dictionary = Modules.DATA[id]
	var result := []
	if terms:
		for word in Text.terms(entry): result.append([L.t(word),L.t(Text.TERMS[word])])
		return result
	var elite := Modules.has_elite(entry)
	var single := L.msg("dock_single_use") if entry.get("instant",false) or entry.get("stored",false) else L.msg("archive_index_effect")
	var limit := Text.limits(entry)
	var upper := Text.limits(entry,-1,true)
	result.append([L.msg("standard") if elite else single,L.effect(id),"" if limit==single else limit])
	if elite: result.append([L.msg("build_panel_elite"),L.effect(id,true),upper if upper!=limit else ""])
	var note := Text.rule_text(id)
	if not note.is_empty(): result.append([L.msg("dock_notes"),note])
	var story := L.module_text(id,"story")
	if not story.is_empty(): result.append([Lex.line("archive_index_log",L.english),story])
	return result

static func faction_file(faction: int, stacks: int) -> Array:
	# Isolate the layer preview from the player's real equipment.
	var build := Run.P.new()
	build.layers[faction] = stacks if faction not in [Run.P.SEAT,Run.P.SOLO] else 0
	build.pieces[faction] = Run.P.FIRST[faction]
	build.compile_stats()
	var effects := FX.describe(build,faction)
	var result := [[L.msg("training_desk_active_at")%Run.P.FIRST[faction],effects[0]]]
	if Run.P.SECOND[faction]: result.append([L.msg("pact_atlas_upgrade_at")%Run.P.SECOND[faction],effects[1]])
	return result

static func enemy_file(key: String) -> Array:
	var result := []
	for row: Array in Best.Files.SKILLS.get(key,[]):
		result.append([L.t(row[0]),L.t(row[1])])
	return result

static func topics() -> Array:
	return Lex.EN.glossary if L.english else Lex.ZH.glossary

static func topic_file(index: int) -> Array:
	var entry: Array = topics()[index]
	return [[Lex.line("archive_index_mechanics",L.english),entry[1]],[Lex.line("archive_index_in_practice",L.english),entry[2]]]

# The handbook groups measurements, combat terms and named moves. Keep
# those breaks in the bridge face, whose Latin metrics differ from Dock.
static func _wrap(text: String, font: Font, pt: int) -> String:
	var lines := Text.effect_lines(text,WIDTH,pt)
	var widest := WIDTH
	for line in lines:
		widest = maxf(widest,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x)
	if widest>WIDTH: lines = Text.effect_lines(text,floorf(WIDTH*WIDTH/widest),pt)
	return "\n".join(lines)

# Measure only on selection, never on each tick of the animated drum.
static func paginate(sections: Array, font: Font) -> Array:
	var sheets := [[]]
	var y := 0.0
	for section: Array in sections:
		var pt := 24
		var body := _wrap(section[1],font,pt)
		var height := font.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,WIDTH,pt).y
		while pt>17 and height+42>HEIGHT:
			pt -= 1
			body = _wrap(section[1],font,pt)
			height = font.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,WIDTH,pt).y
		if y>0 and y+height+42>HEIGHT:
			y = 0.0
			sheets.append([])
		var limit: String = section[2] if section.size()>2 else ""
		sheets.back().append({"label":section[0],"body":body,"limit":limit,"size":pt,"y":y,"height":height})
		y += 42+height+TEXT_GAP
	return sheets
