extends RefCounted

# Share a single shaped face per weight across the cockpit, dock and comms.
# Body metrics stay close to the combat readouts. Only large legends are tracked.
const MEDIUM := preload("res://assets/bridge/type/bridge/Medium.otf")
const BOLD := preload("res://assets/bridge/type/bridge/Bold.otf")
const MONO := preload("res://assets/bridge/type/sharetechmono/ShareTechMono-Regular.ttf")
const FALLBACK := preload("res://assets/fonts/Dock.otf")

static var _large: FontVariation
static var _small: FontVariation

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
