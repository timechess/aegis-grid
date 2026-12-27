extends "res://src/ui/bridge/instrument.gd"
var projection:=Control.new()
var map_light:=ColorRect.new()
var archive_key:Variant
var projecting:=""
var vector:=-.28
var spread_wing:=.0

const ArchiveIndex := preload("archive_index.gd")
const Badges := preload("res://src/render/FactionBadges.gd").BADGES
var files := ArchiveIndex.new()
var filter_id := -1
var contact_mask := ShaderMaterial.new()
var contact_light: ShaderMaterial

func attach_projector() -> void:
	files.prepare(catalog)
	contact_light = fleet.material
	contact_mask.shader = preload("res://assets/shaders/Silhouette.gdshader")
	projection.size=Vector2(320,320)
	projection.mouse_filter=Control.MOUSE_FILTER_IGNORE
	projection.pivot_offset=projection.size*.5
	projection.material=shader("hull")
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

func specimen(group:String,key:Variant,p:Vector2,k:float,rotation_:float) -> void:
	var appear:=1. if prefs.steady or (path_pair=="catalog" and tick>=trace) else smoothstep(0.,.35,tick-trace)
	if path_pair=="catalog" and k>.8:k=lerpf(.86,1.07,clampf((radius-298.)/95.,0.,1.))
	k*=.9+.1*appear
	if group=="enemies":
		var rect:Rect2=Best.FOOTPRINT[key]
		displayed.append(fleet)
		var hidden := page in ["db","enemies"] and not identified(key)
		fleet.material = contact_mask if hidden else contact_light
		fleet.rotation = float(Best.ROTATE.get(key,-.36))+rotation_+(.0 if hidden or prefs.steady else .036*sin(tick))
		fleet.scale=Vector2.ONE*Best.view_scale(key)*.69*k
		fleet.position=p-rect.get_center().rotated(fleet.rotation)*fleet.scale
		contact_light.set_shader_parameter("opacity",.23+.77*appear)
		fleet.set_preview(key,.65 if hidden or prefs.steady else tick)
	else:
		displayed.append(projection)
		projection.position=p-Vector2.ONE*160.
		projection.scale=Vector2.ONE*k
		projection.rotation=rotation_
		projection.material.set_shader_parameter("opacity",.23+.77*appear)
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
	map_light.material.set_shader_parameter("phase",1.)
	map_light.material.set_shader_parameter("t",.0 if prefs.steady else tick)
	map_light.material.set_shader_parameter("mission",float(course))
	map_light.material.set_shader_parameter("sweep",sweep+.335)
	map_light.material.set_shader_parameter("ink",1. if search else 0.)
func expedition(c:Vector2,t:float) -> void:
	# Plot a deep-space line of flight with three independent star distances.
	var aim_:=Vector2(.824,-.566)
	var n:=aim_.orthogonal()
	var extent:=202.
	var center:=c+Vector2(0,-9)
	var pivot:=center+Vector2(-6.,-6.)
	for j in 103:
		var u:=fposmod(j*.61803398875-t*(.024+.04*(j%3)),1.)
		var v:=sin(j*71.47)*165.
		var p:=center+aim_*lerpf(-248.,248.,u)+n*v
		var k:=(1.-smoothstep(155.,218.,center.distance_to(p)))
		if k>.02:beam(p,p+aim_*(5.+5.*(j%4)),1.31,Color(Ice,0.),Color(Lit,(.23+.14*(j%4))*k))
	for j in 4:
		var angle:=.401+PI*.5*j
		arc(center,extent,angle,angle+1.17,Color(Ice,.33))
		dot(center+Vector2.from_angle(angle)*extent,Ice,1.7)
	for side:int in [-1,1]:
		var q:=pivot+aim_*108.+n*float(side)*81.
		var a:=q-aim_*43.-n*float(side)*15.
		var b:=q-aim_*53.+n*float(side)*24.
		stroke([a.x,a.y,q.x,q.y,b.x,b.y],Color(Ice,.31),1.82)
		for j in 5:
			var h:=pivot+aim_*(136.+23.*j)+n*side*(74.-24.*j)
			if (h-center).length()>202.:continue
			line(h.x,h.y,h.x+3,h.y+6,Color(Ice,.49),1.23)
		var exhaust:=pivot-aim_*(Fighter.NOZZLE.y*2.85)+n*(side*Fighter.NOZZLE.x*2.85)
		beam(exhaust,exhaust-aim_*118.,11.,Color(iceblue,.57),Color(Ice,0.))
		beam(exhaust,exhaust-aim_*108.,3.,Color(Pale,.9),Color(Ice,0.))
		shine(exhaust,Ice,4.8)
	var heading:=aim_.angle()+PI*.5
	for j in 12:
		var p:=pivot+aim_*(146.+j*5.)
		dot(p,Color(Lit,.41+.39*cos(j*.67-t*3.7)),1.53)
	hull(0,pivot,2.85*(.87+.13*rise),.71+.29*rise,heading,.67)
func autopilot(c:Vector2,t:float) -> void:
	var x:=c.x
	var y:=c.y-12.
	var p:=Vector2(x,y)
	# Independent guidance loops and paired navigation sensors.
	for i in 3:
		var a:=TAU/3.*i+t*.17
		arc(p,166.,a,a+1.81,Color(Ice,.45),1.38)
		arc(p,160.,a,a+.41,Color(Ice,.82),2.)
		diamond(p+Vector2.from_angle(a)*166.,5.,Lit)
	for side:int in [-1,1]:
		for j in 6:
			var h:=-100.+j*40
			var a:=p+Vector2(185.*side,h)
			var b:=p+Vector2(131.*side,h)
			var d:=p+Vector2(88.*side,h*.64)
			var e:=p+Vector2(48.*side,h*.64)
			var o:=sin(t*2.86+j*1.4)
			var col:=Color(Ice,.45+.24*o)
			stroke([a.x,a.y,b.x,b.y,d.x,d.y,e.x,e.y],col,1.34)
			var f:=fposmod(t*.51+j*.329,1.)
			var loc:=a.lerp(b,3.*f) if f<.333 else (b.lerp(d,3.*f-1.) if f<.666 else d.lerp(e,3.*f-2.))
			diamond(a,6.9,col,false)
			shine(loc,Lit,2.55)
		for j in 11:
			var h:=-96.+j*19.
			var w:=1.+absf(cos(t*2.14+j*1.35))*13.
			line(x+side*208,y+h,x+side*(208+w),y+h,Color(Ice,.57),1.7)
	for j in 4:
		var theta:=PI*(.25+j*.5)
		var point:=p+Vector2.from_angle(theta)*132.
		arc(point,10.,0,TAU,Color(Ice,.39))
		cross(point,6.,Dim)
	var dir_:=.076*sin(t*.87)
	hull(0,p,2.66*(.83+.17*rise),.61+.39*rise,dir_,.21+.11*cos(t*.71))
func gauntlet(c:Vector2,t:float) -> void:
	var p:=c+Vector2(0,-11.)
	var progress:=fposmod(t*.32,7.)
	var count:=Best.SECTIONS[2].length()
	var target:=int(progress)%count
	# The seven nodes follow the project's roster. The selection is a preview.
	for j in count:
		var a:=lerpf(-.28,PI+.28,j/(count-1.))
		var q:=p+Vector2(cos(a)*214.,-sin(a)*157.)
		var focus:=j==target
		var ink:=Lit if focus else Dim
		diamond(q,12.,Color(Ice,.49),false)
		diamond(q,6.,ink,focus)
		if focus:shine(q,Frost,4.8)
		elif j<count-1:
			var b:=lerpf(-.28,PI+.28,(j+1)/(count-1.))
			ellipse(p,214,157,-b+.094,-a-.094,Color(Ice,.52),1.18,32)
	var id_:String=Best.SECTIONS[2][target]
	var clock_:=(progress-target)
	var vis:=1. if prefs.steady else smoothstep(0.,.054,clock_)*(1.-smoothstep(.94,1.,clock_))
	var center:=p+Vector2(0,8.)
	specimen("enemies",id_,center,.617*(.89+.11*vis),0.)
	fleet.material.set_shader_parameter("opacity",vis)
	for sign_:int in [-1,1]:
		var q:=p+Vector2(160.*sign_,106)
		stroke([q.x,q.y-34,q.x,q.y,q.x-48*sign_,q.y],Color(Ice,.61),1.9)
	tag(c.x-119,c.y+121,Lex.legend("tgt_02d")%(target+1),16,Ice,238,1,mono)
func planet_map(n:int) -> void:
	var c:=hub+Vector2(0,-22)+view*4.
	var r:=118.
	if path_pair=="radio":
		var blend:=journey if not backwards else 1.-journey
		c=hub+Vector2(0,-22.*(1.-blend))+view*4.
		r=lerpf(118.,144.,blend)
	var angle:=vector
	var t:=0. if prefs.steady else tick
	var scale_:=.86+.14*rise
	var reach:=Vector2(241,68)*scale_
	if n==1:expedition(c,t)
	elif n==2:autopilot(c,t)
	elif n==3:gauntlet(c,maxf(0.,t))
	elif n==4:
		reticle(c,145.)
		specimen("enemies","V",c,.92,.1)
		for j in 3:
			var a:=.34*t+TAU*j/3.
			arc(c,179.,a,a+1.35,Color(Ice,.57),1.8)
			diamond(c+Vector2.from_angle(a)*179.,5.1,Ice)
	else:
		project_globe(c,r,n)
		draw_set_transform(c,angle)
		# The near track crosses the disc. The far side ends at the actual limb.
		for j in 3:
			var rad:=reach*(1.-.058*j)
			var a:=acos(sqrt(clampf((r*r-rad.y*rad.y)/(rad.x*rad.x-rad.y*rad.y),0.,1.)))
			var col:=Color(Ice,.8 if j==0 else .28)
			ellipse(Vector2.ZERO,rad.x,rad.y,-a,PI+a,col,1.2,164)
		for j in 150:
			var pos:=Vector2.from_angle(j*TAU/150.)
			var p:=pos*reach
			if p.y<0. and p.length()<r:continue
			draw_line(p,p+pos*(9. if j%5==0 else 4.),Color(Ice,.56),1.,true)
		var count:=15
		for j in count:
			var a:=.12+j*2.901/(count-1.)
			var p:=Vector2.from_angle(a)*reach
			var boss:=j+1 in Voyage.BOSS
			if boss:
				diamond(p,9.,Ink)
				diamond(p,8.,Lit,false)
				diamond(p,4.,Frost)
			else:
				dot(p,Ink,4.3)
				arc(p,4.1,0,TAU,Lit,1.3)
		var v:=.13+2.88*fposmod(t*.154,1.)
		ellipse(Vector2.ZERO,reach.x,reach.y,maxf(.11,v-.39),v,Frost,2.6)
		shine(Vector2.from_angle(v)*reach,Ice,5.2)
		draw_set_transform(Vector2.ZERO)
		for j in 2:
			var p:=c+Vector2.from_angle(-.92+j*PI+.25*sin(t*.29))*r
			shine(p,Ice,1.8)
	tag(hub.x-182,hub.y-217,Lex.legend("nav_02d")%(n+1),16,Lit,364,1,mono)
	label(hub.x-184,hub.y+181,MODES[n][0],31,Frost,368,1)
	tag(hub.x-182,hub.y+214,[Lex.legend("tag_15_waves"),Lex.legend("deep_space"),Lex.legend("auto_pilot"),Lex.legend("tag_07_targets"),Lex.legend("simulation")][n],16,Ice,364,1,small)
func formation() -> void:
	var c:=hub+view*4.
	var v:=spread_wing
	var n:=int(chosen==1)
	tag(c.x-188,c.y-216,Lex.legend("ag_fleet"),16,Lit,376,1,mono)
	for j in 3:
		var a:=j*TAU/3+tick*.045
		arc(c,191,a,a+1.31,Color(Ice,.48),1.)
		dot(c+Vector2.from_angle(a)*191,Ice,1.8)
	var core:=c+Vector2(0,29.-38.*drive_mode-v*82.)
	var wing:=lerpf(lerpf(4.10,3.71,drive_mode),1.92,v)
	if v>.001:
		for j in 2:
			var p:=core+Vector2(-144 if j==0 else 144,146)*v
			beam(core,p,1.3,Color(Ice,.72*v),Color(Ice,.31*v))
			hull(j+1,p,1.43,.86*v,0.,.19)
		var tail:=core+Vector2(0,196)*v
		beam(core,tail,1.,Color(Ice,.51*v),Color(Ice,.18*v))
		hull(3,tail,1.21,.69*v,0.,.28)
	for j:int in [-1,1]:
		var p:=core+Vector2(j*8.5,32.)*wing
		beam(p,p+Vector2(0,48.),3.2,Color(Ice,.78),Color(Ice,.01))
		shine(p,Ice,2.4)
	hull(0,core,wing,1.,.0,.3*v)
	label(c.x-189,c.y+185,Msg.optics_solo_pilot if n==0 else Msg.optics_joint_defense,30,Pale,378,1)
	tag(c.x-150,c.y+219,Lex.legend("tag_01_pilot") if n==0 else Lex.legend("tag_02_04_pilots"),16,Ice,300,1,small)
func database() -> void:
	var c:=hub+view*4.
	var code:String=INDEX[chosen][2]
	reticle(c,155.)
	tag(c.x-160,c.y-214,Lex.legend("id_02d")%(chosen+1),17,Ice,320,1,mono)
	var modules := catalog if filter_id<0 else files.by_faction[filter_id]
	var key: Variant = [modules[mini(gallery.plugins,modules.size()-1)],gallery.factions,files.targets[gallery.enemies]][chosen]
	specimen(code,key,c,1.07,.0)
	var count:int=[catalog.size(),Pact.NAMES.size(),Enemy.ROWS.size()][chosen]
	label(c.x-235,c.y+201,(Lex.line("optics_files",Copy.english))%count,26,Lit,470,1)
	for j in 3:
		line(c.x-26+j*21,c.y+224,c.x-16+j*21,c.y+224,Lit if chosen==j else Line,2.7)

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
