extends RefCounted

const Marks := preload("ModuleMarks.gd")
static var cache: Dictionary[int,Texture2D] = {}

# Sockets need thicker lines than the inspection lens. Render the three
# principal sizes separately so zooming out never blurs the section edges.
static func pyramid(n: int) -> Image:
	var tail := Marks.raster(n,32)
	tail.generate_mipmaps()
	var data := Marks.raster(n,128).get_data()
	data.append_array(Marks.raster(n,64).get_data())
	data.append_array(tail.get_data())
	return Image.create_from_data(128,128,true,Image.FORMAT_RGBA8,data)

static func texture(n: int) -> Texture2D:
	if not cache.has(n):
		cache[n] = ImageTexture.create_from_image(pyramid(n))
	return cache[n]

static func paint(c: Control,n: int,p: Vector2,side: float) -> void:
	if side*c.get_screen_transform().x.length()>128.0:
		Marks.paint(c,n,p,side)
		return
	var tex := texture(n)
	var rect := Rect2(p-Vector2.ONE*side*.5,Vector2.ONE*side)
	c.draw_texture_rect(tex,Rect2(rect.position+Vector2(0,side*.019),rect.size),false,Color("040c1880"))
	c.draw_texture_rect(tex,rect,false)
