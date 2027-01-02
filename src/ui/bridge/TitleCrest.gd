extends RefCounted

# Four original cut-metal glyphs. Rasterize the paths once at high resolution
# so the narrow stencil gaps survive the visor's fractional startup scale.
const PATHS := """<svg xmlns="http://www.w3.org/2000/svg" width="534" height="108" viewBox="0 0 534 108">
<defs>
<linearGradient id="ice" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="10" y2="105">
 <stop stop-color="#f5ffff" offset="0"/><stop stop-color="#ecfbff" offset=".42"/>
 <stop stop-color="#c7edff" offset=".54"/><stop stop-color="#ffffff" offset=".565"/>
 <stop stop-color="#daedff" offset=".83"/><stop stop-color="#8accfb" offset="1"/>
</linearGradient>
</defs>
<g transform="translate(23,0) skewX(-10)" fill="url(#ice)">
<path d="M10 7H98L90 15V43H10Z M23 16V21H78V16Z M23 29V34H78V29Z
 M17 48H31L27 55H44V47H57V55H96L86 65H57V71H90L81 80H57V87H103L91 98H-5L4 87H44V80H13L22 71H44V65H20L14 71H0Z"/>
<g transform="translate(113)">
 <path d="M19 4H33L29 14H51L44 25H24L15 43H23V32H35V43H49L43 53H35V62L48 60L42 72L35 73V94L23 103V75L-1 79L3 66L23 64V53H1V44L10 25H0L5 14H15Z"/>
 <path d="M58 4H72V24H92V86H104L96 98H86L79 92V36H72V46L69 68L62 85L50 101H36L51 78L58 60V36H45L51 24H58Z"/>
</g>
<g transform="translate(278)">
 <path d="M15 4H28V30H42L37 42H28V94L15 103V42H-2L4 30H15Z"/>
 <path d="M56 5H70V20H91V89L82 99H61L53 87H77V32H70L68 57L62 75L48 98H33L49 71L55 51L56 32H36L41 20H56Z
 M37 46H49L43 71H31Z M94 46H105L111 73H99Z"/>
</g>
<g transform="translate(399)">
 <path d="M7 6H22L32 23H17Z M-2 34H27V72L42 62V76L12 97V46H4Z"/>
 <path d="M50 5H65L73 24H59Z M34 21H48L53 42L65 59L76 42L86 10H102L88 48L74 69L87 81L108 97H86L65 79L46 97H26L56 69L42 48Z"/>
</g>
</g>
</svg>"""

static var _texture: ImageTexture
static func texture() -> ImageTexture:
	if _texture==null:
		var image:=Image.new()
		if image.load_svg_from_string(PATHS,3.)!=OK:return null
		image.generate_mipmaps()
		_texture=ImageTexture.create_from_image(image)
	return _texture
