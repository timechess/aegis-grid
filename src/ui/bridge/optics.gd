extends "res://src/ui/bridge/instrument.gd"
var projection:=Control.new()
var map_light:=ColorRect.new()
var archive_key:Variant
var projecting:=""

const ArchiveIndex := preload("archive_index.gd")
const Badges := preload("res://src/render/FactionBadges.gd").BADGES
var files := ArchiveIndex.new()
var filter_id := -1
var contact_mask := ShaderMaterial.new()
var contact_light: ShaderMaterial

func attach_projector() -> void:
	files.prepare(catalog)
	contact_light = fleet.material
	contact_mask=shader("hull")
	contact_light.set_shader_parameter("scanner",true)
	contact_mask.set_shader_parameter("scanner",true)
	contact_mask.set_shader_parameter("unknown",true)
	projection.size=Vector2(320,320)
	projection.mouse_filter=Control.MOUSE_FILTER_IGNORE
	projection.pivot_offset=projection.size*.5
	projection.material=shader("hull")
	projection.material.set_shader_parameter("scanner",true)
	projection.draw.connect(display_glyph)
	add_child(projection)
	projection.hide()
	map_light.size=Vector2(304,304)
	map_light.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_light.material=shader("map")
	map_light.show_behind_parent=true
	add_child(map_light)
	map_light.hide()

func display_glyph() -> void:
	if projecting=="plugins":
		Marks.paint(projection,archive_key,Vector2(160,160),257.0)
	elif projecting=="factions":
		projection.draw_texture_rect(Badges[archive_key],Rect2(33,33,254,254),false)

func identified(key: String) -> bool:
	return flow!=null and flow.session.known(key)

func to_global_point(p:Vector2) -> Vector2:
	return get_global_transform()*p

func specimen(group:String,key:Variant,p:Vector2,k:float,rotation_:float) -> void:
	var appear:=1. if prefs.steady or (path_pair=="catalog" and tick>=trace) else smoothstep(0.,.35,tick-trace)
	if path_pair=="catalog" and k>.8:
		p=taken
		k=lerpf(1.12,.86,lift_sample)
	k*=.9+.1*appear
	if group=="enemies":
		var rect:Rect2=Best.FOOTPRINT[key]
		displayed.append(fleet)
		var hidden := page in ["db","enemies"] and not identified(key)
		fleet.material = contact_mask if hidden else contact_light
		var drift := rotation_+(.0 if hidden or prefs.steady else .036*sin(tick))
		fleet.rotation = float(Best.ROTATE.get(key,-.36))+drift
		fleet.scale=Vector2.ONE*Best.view_scale(key)*.69*k
		fleet.position=p-rect.get_center().rotated(drift)*fleet.scale
		fleet.material.set_shader_parameter("opacity",.23+.77*appear)
		fleet.material.set_shader_parameter("line_phase",anim)
		fleet.material.set_shader_parameter("scan_center",to_global_point(p))
		if hidden:
			var x:=p.x-144.
			var a:=Vector2(x,p.y)
			var b:=a+Vector2(288.,0.)
			draw_rect(Rect2(a-Vector2(0.,29.),Vector2(288.,58.)),Color("04101eee"))
			for side:int in [-1,1]:
				var d:=Vector2(0.,29.*side)
				beam(a+d,b+d,1.51,Color(Lit,.63),Color(Ice,.08))
				var end:=p+Vector2(138.*side,0.)
				draw_line(end-Vector2(0.,8.),end+Vector2(0.,8.),Ice,2.26,true)
			label(x+17.,p.y+8.,Msg.incoming_fleet_unseen,24,Frost,254.,1)
		fleet.set_preview(key,.65 if hidden or prefs.steady else tick)
	else:
		displayed.append(projection)
		projection.position=p-Vector2.ONE*160.
		projection.scale=Vector2.ONE*k
		projection.rotation=rotation_
		projection.material.set_shader_parameter("opacity",.23+.77*appear)
		projection.material.set_shader_parameter("line_phase",anim)
		projection.material.set_shader_parameter("scan_center",to_global_point(p))
		if projecting!=group or archive_key!=key:
			archive_key=key
			projecting=group
			projection.queue_redraw()
	if appear<1.:
		var a:=p+Vector2(0,145.-appear*290.)*k
		beam(a-Vector2(134,0)*k,a+Vector2(134,0)*k,1.55,Color(Ice,.12),Color(Frost,.94))
		halo(a,186,26,Color(Ice,.32*sin(PI*appear)))
func reticle(p:Vector2,r:float) -> void:
	for j in 4:
		var a:=j*PI*.5+PI*.25
		var n:=Vector2.from_angle(a)*1.414213
		var arm:=n*r
		var loc:=p+arm
		stroke([loc.x-n.x*23,loc.y,loc.x,loc.y,loc.x,loc.y-n.y*22],Color(Lit,.63),1.64)
		arc(p,r*1.03,a-.15,a+.15,Color(Ice,.59),1.)
		dot(p+n*r*.75,Dim,1.21)
	beam(p+Vector2(-r*1.31,0),p+Vector2(r*1.31,0),.94,Color(Ice,.38),Color(Ice,.12))
	beam(p+Vector2(0,-r*1.31),p+Vector2(0,r*1.31),.94,Color(Ice,.38),Color(Ice,.12))
func project_globe(c:Vector2,r:float,course:int,sweep:=0.,search:=false) -> void:
	map_light.position=c-Vector2.ONE*r*1.29
	map_light.size=Vector2.ONE*r*2.58
	displayed.append(map_light)
	map_light.material.set_shader_parameter("t",.0 if prefs.steady else tick)
	map_light.material.set_shader_parameter("mission",float(course))
	map_light.material.set_shader_parameter("sweep",sweep+.335)
	map_light.material.set_shader_parameter("ink",1. if search else 0.)
func current_list() -> Array:
	if page=="plugins": return catalog if filter_id<0 else files.by_faction[filter_id]
	if page=="factions": return range(Pact.NAMES.size())
	return files.targets

func entry_name(k: Variant) -> String:
	if page=="plugins": return Copy.module_text(k,"name")
	if page=="factions": return Copy.t(Pact.NAMES[k])
	if not identified(k): return Copy.msg("incoming_fleet_unseen")
	return Copy.t(Enemy.caption(k)).get_slice(" · ",0)

func paragraph(x:float,y:float,body:String,width:float,sz:=25,col:=Pale) -> float:
	var lines := F.get_multiline_string_size(body,0,width,sz)
	draw_multiline_string(F,Vector2(x,y),body,0,width,sz,-1,col)
	return y+lines.y+15
