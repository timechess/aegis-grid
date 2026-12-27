extends "res://src/ui/bridge/dossier.gd"

# Chart and route inputs are read from the same session as the combat simulation.
func window_label() -> void:
	if page in ["solo","multi"]:
		tag(118,410,Lex.legend("flight"),18,Dim,156,1,small)
		for off:int in [-1,1]:
			line(196+off*49,452,196+off*49,699,Color(Line,.51))
			dot(Vector2(196+off*49,451),Dim,2.)
			dot(Vector2(196+off*49,699),Dim,2.)
		if page=="solo":
			keycap(120,513,154,Msg.bay_tutorial,"lesson",hot=="lesson",21)
		if menu()[chosen][2]!="m4":
			keycap(120,641 if page=="solo" else 585,154,Msg.clear_records_records,"records",hot=="records",21)
	elif page=="db":
		keycap(119,581,159,Msg.bay_port_guide,"book",hot=="book",21)
	elif page not in ["profile","confirm"]:
		grip()

func manifest() -> void:
	var c := hub+view*3.
	var en := Copy.english
	var subject := MODES[mode][0] as String
	var info := ""
	var section := Lex.legend("flight_saved")
	if page=="confirm" and confirmation=="lesson":
		subject=Msg.bay_first_sortie
		section=Lex.legend("pilot_training")
		info=Lex.line("bay_seven_flight_lessons",en)
		hull(0,c-Vector2(0,6),2.52,1.,.12*sin(anim))
	else:
		var saved:Dictionary=flow.session.profile(mode).progress
		if not saved.is_empty():
			info=Modes.progress(saved)
			if mode!=Voyage.Mode.RUSH:
				info=Copy.t(Voyage.LEVELS[saved.difficulty])+"    /    "+info
			if page=="confirm":
				if confirmation=="rescue":
					subject=Msg.bay_rescue_pending
					section=Lex.legend("rescue_02d")%saved.rescues
				else:
					subject=Msg.bay_replace_progress
					section=Lex.legend("flight_replace")
			elif saved.stop in ["reward","dock","fitting","draft","overtime","battle","interval","breach"]:
				section=Lex.legend("flight_alt")+str(saved.stop).to_upper()
			var marks := Modes.progress_marks(saved)
			for j in marks.y:
				var a:=TAU*j/marks.y-PI*.5
				var pt:=c+Vector2.from_angle(a)*128.
				var lit:=j<marks.x
				arc(c,128.,a,a+.34*15./marks.y,Ice if lit else Line,2.)
				if mode==Voyage.Mode.RUSH or j+1 in Voyage.BOSS:diamond(pt,7,Lit if lit else Dim,false)
				else:dot(pt,Lit if lit else Dim,3.2)
		logo(c,95.,true)
	tag(c.x-209,c.y-206,section,18,Ice,418,1,mono)
	label(c.x-229,c.y+197,subject,36,Frost,458,1)
	label(c.x-218,c.y+246,info,24,Lit,436,1)
	if page=="confirm" and confirmation=="new":
		tag(1210,844,Lex.legend("replace")+MODES[mode][1].to_upper(),18,Lit,442,1,mono)

func destination() -> void:
	var x:=1186.
	planet_map(mode)
	side_title(MODES[mode][0],Lex.legend("nav")+MODES[mode][1].to_upper(),x,271)
	if mode!=Voyage.Mode.RUSH:
		label(117,518,Msg.bay_level,23,Lit,161,1)
		tag(109,609,"%02d"%(category+1),67,Frost,178,1,heavy)
		tag(110,650,Lex.legend("level"),15,Ice,176,1,small)
		quadrant()
	else:
		# The trial parks the illuminated selector at three o'clock.
		var left:=x+58.
		diamond(Vector2(left-22,488),6.,Ice,false)
		label(left,497,Msg.bay_rules,26,Ice)
		rule(left-1,521,426,Color(Dim,.69))
		paragraph(left,578,Copy.t(Modes.COPY[mode]),400,30)
	var docked:=mode in [Voyage.Mode.STANDARD,Voyage.Mode.AUTO]
	var legend:=Lex.legend("preflight") if docked else Lex.legend("launch")
	if Copy.english and not docked:legend=OS.get_keycode_string(KEY_ENTER).to_upper()
	main_key(x,910,515,Msg.bay_begin_route if docked else Msg.handbook_launch,"engage",legend)
