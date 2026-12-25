extends Control
var game
var ivory=Color("fff0cc")
var gold=Color("edbb72")
var dark=Color("090918ef")
var cyan=Color("87e4dc")
func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE

func label(p,s,px=15,col=Color.WHITE,center=false):
	var font=ThemeDB.fallback_font
	if center:p.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,dark)
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func bar(p,width,h,ratio,color):
	draw_rect(Rect2(p-Vector2(2,2),Vector2(width+4,h+4)),dark)
	draw_rect(Rect2(p,Vector2(width*clampf(ratio,0,1),h)),color)

func _draw():
	var g=game
	var x=size.x*.5
	var y=size.y
	var h=g.hero
	var center=Vector2(x,y*.49)
	if g.stopped or g.result!="":
		draw_rect(Rect2(Vector2.ZERO,size),Color("070514c9"))
		label(center,"P A U S E D" if g.stopped else g.result,32,ivory,true)
		label(center+Vector2(0,45),"Esc   Resume     /     R   Checkpoint     /     Shift R   Start over" if g.stopped else ("R   Play again" if g.result=="THE LAST BELL" else "R   Retry checkpoint"),16,gold,true)
		return
	if g.state=="film":
		draw_rect(Rect2(0,0,size.x,56),Color.BLACK)
		draw_rect(Rect2(0,y-104,size.x,104),Color.BLACK)
		label(Vector2(size.x-274,35),("V   Voice on    " if g.voice_on else "V   Read aloud    " if not g.voices.is_empty() else "")+"ENTER    Next",13,Color("928980"))
		label(Vector2(x,y-67),g.shot[1],15,gold,true)
		label(Vector2(x,y-31),g.shot[2],21,ivory,true)
		return
	if g.state=="cross":return
	for a in g.foes:
		if a.life<=0:continue
		var p=g.cam.unproject_position(a.position+Vector3.UP*(2.78 if a.role in [2,6] else 2.26))
		var w=58.
		if a.role==3:
			w=382.
			p=Vector2(x,51)
			label(p-Vector2(0,11),"V R I K O D A R A     /     "+("THE WATCH" if g.phase==1 else "BLOOD TIDE"),15,ivory,true)
		bar(p-Vector2(w*.5,0),w,5,a.life/a.maximum,Color("d53f38"))
		bar(p-Vector2(w*.5,-7),w,3,a.posture/a.limit,gold)
		if a.mode=="broken":label(g.cam.unproject_position(a.position+Vector3.UP*1.5),"E   EXECUTE",16,gold,true)
		if a.mode=="wind" and a.duration-a.age<.18:label(g.cam.unproject_position(a.position+Vector3.UP*1.6),"◆",24,ivory,true)
	label(Vector2(33,39),"R U D R A",16,ivory)
	bar(Vector2(34,52),196,9,h.life/h.maximum,Color("df4738"))
	bar(Vector2(34,67),196,3,1.-h.cooldown/.56,cyan)
	if g.room>0:
		bar(Vector2(34,82),112,4,g.heat,gold)
		label(Vector2(157,89),"Q   AGNI",13,gold if g.heat>=.99 else Color.GRAY)
	if h.mode=="charge":bar(g.cam.unproject_position(h.position)-Vector2(40,-15),80,6,g.power,gold)
	label(Vector2(size.x-152,41),["I    RIVER STEPS","II    COURT OF ASH","III    THE RECORDS","IV    THE WATCH"][g.room],14,gold,true)
	if g.state=="ritual":
		var w=.2+minf(.22,g.tries*.04)
		label(Vector2(x,75),"THE FOUR KNOCKS     /     %d OF %d DEFLECTED"%[g.beat_hits,maxi(1,3-g.tries)],16,gold,true)
		label(Vector2(x,y-127),"F    NOW" if g.beat_timer<=w else "Wait for the spark, then press F",19,cyan if g.beat_timer<=w else ivory,true)
		bar(Vector2(x-112,y-109),224,5,1.-g.beat_timer/1.55,cyan if g.beat_timer<=w else gold)
	if g.state=="seek":
		var p=g.cam.unproject_position(g.goal+Vector3.UP*1.76)
		p.x=clampf(p.x,124.,size.x-124.)
		p.y=clampf(p.y,124.,y-96.)
		label(p,"◆",22,gold,true)
		label(p-Vector2(0,28),("E    " if h.position.distance_to(g.goal)<2.37 else "")+g.task,16,ivory,true)
	if g.note_time>0:label(Vector2(x,y-77),g.note,17,ivory,true)
	if g.room==0 or g.time<18.:
		label(Vector2(x,y-28),"WASD   Move       J   Strike       K   Hold heavy       SPACE   Evade       F   Parry       E   Interact / Execute       ESC   Pause",14,ivory,true)

