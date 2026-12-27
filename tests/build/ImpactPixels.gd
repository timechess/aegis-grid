extends "res://tests/fixtures/TestTree.gd"

const Renderer := preload("res://src/render/ModuleRenderer.gd")
const Feedback := preload("res://src/render/CombatFeedback.gd")
const LIFE := Renderer.TrailArt.Exhaust.AFTERGLOW
var view := SubViewport.new()
var canvas := Node2D.new()
var length := 0
var age := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("ImpactPixels requires a graphical display")
		quit(1)
		return
	call_deferred("sample")

func paint() -> void:
	var a := Vector2(96,96)
	Renderer.draw_rays(canvas,[{"kind":93,"a":a,"b":a+Vector2.RIGHT*length,"color":Color("f1bc7c"),"life":LIFE,"end":LIFE,"first":true,"weak":false,"layers":120,"radius":0,"contacts":[a+Vector2.RIGHT*length]}],age,null,null,false)
func frame(item: CanvasItem) -> Image:
	item.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()

func sample() -> void:
	view.size = Vector2i(320,192)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	await exhaust()
	view.size = Vector2i(384,384)
	await shatter()
	finish_suite()

func exhaust() -> void:
	view.add_child(canvas)
	canvas.draw.connect(paint)
	for sample_at: Array in [[0,5],[153,5],[153,23],[153,34],[153,LIFE]]:
		length = sample_at[0]
		age = sample_at[1]
		var img := await frame(canvas)
		var pixels := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a>0.25: pixels += 1
		print("93 length=",length," age=",age," pixels=",pixels)
		var valid := pixels==0 if age==LIFE else pixels>=(10 if age==34 else 100)
		check(valid,"Unexpected impact coverage at length %d age %d: %d pixels"%[length,age,pixels])
	canvas.queue_free()

func shatter() -> void:
	var fx := Feedback.new()
	var duel := Feedback.Duel.new()
	view.add_child(fx)
	for kind: String in ["win","loss"]:
		fx.receive(kind,Vector2(view.size)/2,Vector2.UP,17,{"kick":false,"hitstop":false},false)
		fx.advance_fx(0.14,Vector2.ZERO)
		var burst := await frame(fx)
		fx.shatter(duel,0.63)
		var first := await frame(fx)
		check(first.get_data()!=burst.get_data(),kind+" draws fragments over the blast")
		# Extra display frames at a fixed age must never shift the fragments.
		var repeated := await frame(fx)
		check(first.get_data()==repeated.get_data(),kind+" fragments stay fixed on redraw")
		fx.advance_fx(0.4,Vector2.ZERO)
		var expired := await frame(fx)
		check(not expired.get_used_rect().has_area(),kind+" leaves no fragments after expiry")
	fx.queue_free()
