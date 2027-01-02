extends RefCounted

# Reserve the cut lettering for the projected controls. Small print and
# the rest of the ship keep the original upright faces and measurements.
const DECK := preload("res://assets/bridge/type/deck/Deck.ttf")
const LATIN := preload("res://assets/bridge/type/deck/BarlowSemiCondensed-SemiBoldItalic.ttf")
const MEDIUM := preload("res://assets/bridge/type/bridge/Medium.otf")
const BOLD := preload("res://assets/bridge/type/bridge/Bold.otf")
const MONO := preload("res://assets/bridge/type/sharetechmono/ShareTechMono-Regular.ttf")
const FALLBACK := preload("res://assets/fonts/Dock.otf")

static var _large: FontVariation
static var _small: FontVariation
static var _legend: FontVariation

# Deck is a small cut-lettering subset. Pick a face for the entire label
# before measuring it. Glyph fallback would interleave sloped and upright
# characters within the same word.
static func legend(text: String) -> Font:
	for i in text.length():
		if not DECK.has_char(text.unicode_at(i)): return display()
	if not _legend:
		_legend=FontVariation.new()
		_legend.base_font=DECK
		_legend.fallbacks=[BOLD,FALLBACK]
		_legend.spacing_glyph=4
	return _legend

static func controls() -> Font:
	var font:=FontVariation.new()
	font.base_font=MEDIUM
	font.spacing_glyph=2
	font.fallbacks=[FALLBACK]
	return font

static func caption(tracking: int, tabular := false) -> Font:
	var font:=FontVariation.new()
	font.base_font=LATIN
	font.spacing_glyph=tracking
	if tabular:font.opentype_features={TextServerManager.get_primary_interface().name_to_tag("tnum"):1}
	font.fallbacks=[body()]
	return font

static func display() -> Font:
	if not _large:
		_large = FontVariation.new()
		_large.base_font = BOLD
		_large.fallbacks = [FALLBACK]
		_large.spacing_glyph = 1
	return _large

static func body() -> Font:
	if not _small:
		_small = FontVariation.new()
		_small.base_font = MEDIUM
		_small.fallbacks = [FALLBACK]
	return _small

static func tech() -> Font:
	return MONO
