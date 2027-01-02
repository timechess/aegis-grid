extends RefCounted

# Navigation sits in the same projection as module art. A silver leading
# face, a shadow facet and a luminous inlay stay legible at 18–48 px.
# Directional controls alone are mirrored. Never flip lettering or the
# canvas transform that the parent uses for a moving instrument panel.
const Chart := preload("StarChart.gd")
const SHAPES := {
	# A bridge seen bow-on, with the central mast over the observation deck.
	"bridge":[
		"M6 39 24 25H40L50 9 60 25H76L94 39 75 36H25Z M9 48 34 53 46 69V87L23 72Z M91 48 66 53 54 69V87L77 72Z",
		"M9 48 34 53 46 69 23 60Z M91 48 66 53 54 69 77 60Z M25 25 6 39 30 33H42L50 9 40 25Z",
		"M23 41H77L69 47H31Z M38 53H62L50 67Z"
	],
	# A folded nose with a tapering return flight, clear of a left paging fin.
	"back":[
		"M5 47 48 12 42 34C77 34 93 49 93 83 81 59 67 54 41 56L47 79Z",
		"M5 47 42 43C78 40 86 62 93 83 81 59 67 54 41 56L47 79Z",
		"M54 63C67 63 80 70 85 86 76 76 65 72 54 72Z"
	],
	# Staggered leaves with a cut corner, for opening the complete manifest.
	"index":[
		"M11 24 23 12H76V20H27L19 28V71H11Z M27 39 38 28H90V77L79 88H27Z M36 43V79H75L81 73V37H42Z",
		"M27 56H36V79H74L90 65V77L79 88H27Z",
		"M44 47H75L68 54H44Z M44 62H68L61 69H44Z"
	],
	"loadout":[
		"M50 4 64 42 59 69H41L36 42Z M28 33 35 66 7 88 13 57Z M72 33 65 66 93 88 87 57Z M36 77H64L58 87H42Z",
		"M50 4 64 42 59 69 50 59Z M7 88 35 66 32 52 18 62Z M93 88 65 66 68 52 82 62Z M38 80H62L58 87H42Z",
		"M50 24 57 47 50 55 43 47Z M77 26 85 39 70 30Z M23 26 15 39 30 30Z M43 91H57L50 97Z"
	],
	"close":[
		"M9 22 21 10 50 41 79 10 91 22 60 50 91 78 79 90 50 59 21 90 9 78 40 50Z",
		"M9 22 50 50 91 22 60 50 91 78 79 90 50 59 21 90 9 78 40 50Z",
		"M11 45 24 50 11 55Z M89 45 76 50 89 55Z"
	],
	"reset":[
		"M9 13 23 25A38 38 0 1 1 13 60L26 58A25 25 0 1 0 33 34L46 45 10 47Z",
		"M23 25 10 47 46 45 33 34Z M13 60 26 58A25 25 0 0 0 76 53H89A38 38 0 0 1 13 60Z",
		"M51 45 61 54 51 64 41 54Z"
	],
	"refresh":[
		"M10 46A41 41 0 0 1 77 19L89 8 90 43 55 42 68 29A28 28 0 0 0 23 46Z M90 54A41 41 0 0 1 23 81L11 92 10 57 45 58 32 71A28 28 0 0 0 77 54Z",
		"M90 43 55 42 68 29 77 19 89 8Z M90 54A41 41 0 0 1 23 81L32 71A28 28 0 0 0 77 54Z",
		"M38 50 50 43 62 50 50 57Z"
	],
	"upgrade":[
		"M8 43 50 9 92 43 82 56 50 33 18 56Z M11 76 50 46 89 76 80 87 50 68 20 87Z",
		"M50 9 92 43 82 56 50 33Z M50 46 89 76 80 87 50 68Z",
		"M37 87 50 78 63 87 50 94Z"
	],
	"launch":[
		"M11 9 96 50 11 91 30 59 65 50 30 41Z",
		"M96 50 11 91 30 59 65 50 30 41 15 16 50 41Z",
		"M5 50 31 44 58 50 31 56Z"
	],
	# Small option selectors use a single broad plane. Standalone paging
	# controls have an additional, detached guide vane.
	"page":[
		"M27 6 85 50 27 94 39 67 57 50 39 33Z",
		"M57 50H85L27 94 39 67Z",
		"M13 24 45 50 13 76 22 50Z"
	],
	"step":[
		"M19 5 84 50 19 95 39 50Z",
		"M39 50H84L19 95Z",
		""
	],
	"apply":[
		"M7 49 21 40 40 56 85 14 95 21 40 86Z",
		"M7 49 40 68 95 21 40 86Z",
		"M64 71 88 46 80 69 59 83Z"
	],
	"save":[
		"M10 48H21V66L31 76H69L79 66V48H90V72L76 86H24L10 72Z M29 37H40V12H60V37H71L50 62Z",
		"M50 12H60V37H71L50 62Z M10 48H21V66L31 76H69L79 66V48H90V72L71 82H29L10 72Z",
		"M27 13H33V32H27Z M67 13H73V32H67Z M37 66H63V71H37Z"
	],
	"fold":[
		"M9 23 18 14H91V77L82 86H9Z M18 28V77H57V23H23Z M66 23V77H77L82 72V23Z",
		"M9 51H18V77H57V51H66V77H77L91 63V77L82 86H9Z",
		"M26 31 50 50 26 69 32 50Z M70 31H77V69H70Z"
	],
	"skip":[
		"M11 15 65 50 11 85 25 50Z",
		"M25 50H65L11 85Z",
		"M70 20 85 12V80L70 88Z"
	]
}
const METAL := '<linearGradient id="face" x2="0.24" y2="1"><stop stop-color="#ffffff"/><stop offset=".48" stop-color="#f5fcff"/><stop offset=".51" stop-color="#c0d8e6"/><stop offset="1" stop-color="#f8fcff"/></linearGradient>'
const SHADE := '<linearGradient id="shade" x2="0.76" y2=".52"><stop stop-color="#94afc8"/><stop offset=".56" stop-color="#7898b9"/><stop offset="1" stop-color="#d1ebfc"/></linearGradient>'
const LIGHT := '<linearGradient id="light" x2=".6" y2=".85"><stop stop-color="#c0faff"/><stop offset="1" stop-color="#61d7ff"/></linearGradient>'
static var cache := {}

static func raster(id: String,reverse := false) -> Image:
	var face: Array = SHAPES[id]
	var paths := ""
	for i in face.size():
		if face[i]=="": continue
		paths += '<path fill="url(#%s)" fill-rule="evenodd" d="%s"/>'%[["face","shade","light"][i],face[i]]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100"><defs>'+METAL+SHADE+LIGHT+'</defs>'+paths+'</svg>'
	var img := Image.new()
	var err := img.load_svg_from_string(svg,2.56)
	assert(err==OK,id)
	img.fix_alpha_edges()
	var span := 28 if id=="step" else 56
	img.resize(span,span,Image.INTERPOLATE_LANCZOS)
	if reverse: img.flip_x()
	return img

static func texture(id: String,reverse := false) -> Texture2D:
	var key := id+"-" if reverse else id
	if cache.has(key): return cache[key]
	var img := raster(id,reverse)
	img.generate_mipmaps()
	cache[key] = ImageTexture.create_from_image(img)
	return cache[key]

static func paint(canvas: CanvasItem,p: Vector2,id: String,span: float,ink: Color,active := false,reverse := false) -> void:
	if ink.a<=0.: return
	var tex := texture(id,reverse)
	var edge := ink.lerp(Color(Color.WHITE,ink.a),.23 if active else .09)
	if active: Chart.glow(canvas,p,Vector2(1.65,1.17)*span,Color(ink,.21*ink.a))
	canvas.draw_texture_rect(tex,Rect2(p-Vector2.ONE*.5*span,Vector2.ONE*span),false,edge)
