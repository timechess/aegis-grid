extends RefCounted

# Localize only presentation. Simulation identifiers, save data, trigger
# lookups and modal commands stay stable when the player switches language.
const Lex := preload("locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const DATA := preload("res://src/build/Modules.gd").DATA
static var EN: Dictionary = Lex.receipt_index()
static var CARDS: Dictionary = Lex.module_index()
static var english: bool:
	get: return Lex.english
	set(value): Lex.english = value
static var bindings := {"move_up":"W","dash":Lex.ZH.instrument.shift,"overdrive":Msg.preferences_space,"fire":Msg.flight_text_lmb,"roll":"R","freeze":"F"}

const ROMAN := ["","I","II","III","IV","V","VI"]
const FIELDS := {"name":0,"normal":1,"elite":2,"note":3,"story":4}

static func module_text(id: int, field: String) -> String:
	var body: String = CARDS[id][FIELDS[field]] if english else DATA[id][field]
	return body.format(bindings) if "{" in body else body

static func effect(id: int, elite := false) -> String:
	return module_text(id,"elite" if elite else "normal")

static func list(names: PackedStringArray) -> String:
	return (", " if english else "、").join(names)

static func compact(value: float) -> String:
	return String.num(snappedf(value,.001)).trim_suffix(".0")

static func msg(id: String) -> String:
	var message := Lex.line(id,english)
	return message.format(bindings) if "{" in message else message

static func t(source: String) -> String:
	return translate(source, english)

static func translate(source: String, in_english: bool) -> String:
	var message: String = EN.get(source,source) if in_english else source
	return message.format(bindings) if "{" in message else message

static func fmt(pattern: String,values: Array) -> String:
	# Resolve names and descriptors before substitution, not the completed line.
	for i in values.size():
		if values[i] is String: values[i] = t(values[i])
	return t(pattern)%values

static func fitted(font: Font,s: String,w: float,pt: int) -> int:
	if w<=0: return pt
	var width := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	if width>w:
		pt = maxi(12,floori(pt*w/width))
		while pt>12 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>w: pt -= 1
	return pt

static func draw(c: CanvasItem,font: Font,p: Vector2,source: String,align: HorizontalAlignment,w: float,pt: int,color: Color) -> void:
	var s := t(source)
	if english or "{" in source: pt = fitted(font,s,w,pt)
	c.draw_string(font,p,s,align,w,pt,color)
