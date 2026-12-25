extends Control
var game
var ivory=Color("fff0ca")
var gold=Color("efb65e")
var dark=Color("0f101ae8")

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
	for a in g.foes:
		if a.life<=0:continue
		var p=g.cam.unproject_position(a.position+Vector3.UP*(2.55 if a.role==2 else 2.2))
		var w=64.
		if a.role==3:
			w=360.
			p=Vector2(x,52)
			label(p-Vector2(0,10),"BLOODMAW   /   KEEPER OF THE SUN",16,ivory,true)
		bar(p-Vector2(w*.5,0),w,5,a.life/a.maximum,Color("e24c3b"))
		bar(p-Vector2(w*.5,-7),w,3,a.posture/a.limit,gold)
		if a.mode=="broken":label(g.cam.unproject_position(a.position+Vector3.UP*1.5),"E    EXECUTE",16,gold,true)
		if a.mode=="wind" and a.duration-a.age<.19:label(g.cam.unproject_position(a.position+Vector3.UP*1.6),"◆",22,ivory,true)
	label(Vector2(36,42),"R U D R A",18,ivory)
	bar(Vector2(36,55),224,10,h.life/h.maximum,Color("de4537"))
	bar(Vector2(36,71),224,3,1.-h.cooldown/.56,Color("8ee5e7"))
	if h.mode=="charge":bar(g.cam.unproject_position(h.position)-Vector2(40,-15),80,6,g.power,gold)
	label(Vector2(size.x-195,40),"SUN COURT    /    %02d"%mini(6,g.wave+1),15,gold)
	if g.time>1.:label(Vector2(size.x-195,63),"%d FPS"%Engine.get_frames_per_second(),13,ivory)
	if g.note_time>0:label(Vector2(x,y*.7),g.note,17,Color("96fdfe"),true)
	if g.intro>0:
		draw_rect(Rect2(0,y-124,size.x,124),dark)
		label(Vector2(x,y-57),"B L O O D M A W",30,ivory,true)
	elif g.result!="" or g.stopped:
		draw_rect(Rect2(Vector2.ZERO,size),Color("09071499"))
		label(center,"PAUSED" if g.stopped else g.result,32,ivory,true)
		label(center+Vector2(0,38),"ESC   Resume" if g.stopped else "R   Fight again",17,gold,true)
	else:
		draw_rect(Rect2(0,y-42,size.x,42),dark)
		label(Vector2(x,y-16),"WASD   Move       J / LMB   Strike       K / RMB   Hold heavy       SPACE   Evade       F   Parry       E   Execute       R   Retry",15,ivory,true)
		if not g.started:label(Vector2(x,y-76),"Move to begin   •   Face your target or stand still to auto-aim",16,gold,true)
