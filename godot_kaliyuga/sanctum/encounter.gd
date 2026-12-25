extends Node3D

const Fighter=preload("fighter.gd")
const WAVES=[[1,1],[2,1],[2,1,1],[2,2,1],[1,2,2],[3]]
const RIGHT=Vector3(.94,0,-.342)
const DOWN=Vector3(.342,0,.94)
var court=preload("court.gd").new()
var sound=preload("sound.gd").new()
var trail=preload("trail.gd").new()
var hud=preload("hud.gd").new()
var cam=Camera3D.new()
var flare=OmniLight3D.new()
var hero
var foes=[]
var wave=-1
var wait=1.
var intro=0.
var time=0.
var freeze=0.
var gate=0.
var kick=Vector3.ZERO
var focus=Vector3.ZERO
var result=""
var queue=""
var buffer=0.
var combo=0
var chain=0.
var power=0.
var strike_at=0.
var last_tip=Vector3.ZERO
var parry_cd=0.
var note=""
var note_time=0.
var started=false
var stopped=false
var dash_dir=Vector3.ZERO
var shrapnel=[]
var sparks=MultiMeshInstance3D.new()
var auto_test=false
var hold=false
var movement=Vector3.ZERO
var hits=0
var parries=0
var executions=0
var frames=[]
var last_frame=0
var captured={}

func _ready():
	auto_test="--spar" in OS.get_cmdline_user_args()
	add_child(court)
	add_child(sound)
	add_child(trail)
	add_child(cam)
	add_child(flare)
	flare.light_color=Color("ff822c")
	flare.omni_range=4.8
	flare.light_energy=0.
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=11.65
	cam.current=true
	hero=spawn(0,Vector3(.5,0,2.7))
	hero.face=-DOWN
	hero.pose(.01)
	hero.play("idle")
	hud.game=self
	add_child(hud)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=BoxMesh.new()
	mm.instance_count=100
	mm.visible_instance_count=0
	sparks.multimesh=mm
	sparks.cast_shadow=0
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	sparks.material_override=mat
	add_child(sparks)
	advance()
	camera(1.)

func spawn(id,p):
	var a=Fighter.new()
	add_child(a)
	a.position=p
	a.setup(id,court)
	return a

func advance():
	wave+=1
	if wave==WAVES.size():
		result="THE SANCTUM IS STILL"
		return
	wait=1.55
	if wave>0:hero.life=minf(hero.maximum,hero.life+24.)
	for i in WAVES[wave].size():
		var p=[Vector3(-3,0,-2.8),Vector3(3,0,-3.45),Vector3(-5,0,1.5)][i]
		if wave==WAVES.size()-1:
			p=Vector3(0,0,-4.95)
			hero.position=Vector3(.45,0,2.9)
			hero.face=Vector3.FORWARD
		elif p.distance_to(hero.position)<3:p=-p
		var a=spawn(WAVES[wave][i],p)
		a.cooldown=.6+i*.4
		a.face=p.direction_to(hero.position)
		a.pose(.01)
		foes.append(a)
	if wave==WAVES.size()-1:
		intro=2.65
		hero.enter("free",0,"idle")
		hero.anim.speed_scale=1.
		hero.pose(.01)
		trail.clear()
		foes[0].play("roar",2.1)
		sound.cue("drum",.55)
		hero.life=minf(hero.maximum,hero.life+50)

func _input(ev):
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode==KEY_R:
			get_tree().reload_current_scene()
			return
		if ev.keycode==KEY_ESCAPE:
			stopped=not stopped
			return
	if stopped or intro>0 or result!="":return
	if ev.is_action_pressed("light_attack") or ev.is_action_pressed("heavy_attack") or ev.is_action_pressed("dash"):
		push("light" if ev.is_action_pressed("light_attack") else ("charge" if ev.is_action_pressed("heavy_attack") else "dash"))
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_F,KEY_SHIFT:push("parry")
			KEY_E:push("execute")
			KEY_J:push("light")
			KEY_K:push("charge")

func push(action):
	started=true
	queue=action
	buffer=.2

func closest(broken=false):
	var best=null
	var dist=INF
	for a in foes:
		if a.life<=0 or (broken and a.mode!="broken"):continue
		var d=hero.position.distance_to(a.position)
		if d<dist:
			best=a
			dist=d
	return best

func aim():
	var a=closest()
	if a:
		var dir=hero.position.direction_to(a.position)
		if movement.length()<.1 or movement.dot(dir)>.35 or auto_test:
			hero.face=dir
			return
	if movement.length()>.1:hero.face=movement

func strike(kind):
	aim()
	combo=combo%3+1 if kind=="light" and chain>0 else 1
	chain=.94 if kind=="light" else 0.
	var idx=combo-1 if kind=="light" else 3
	# Hand socket crosses the forward axis at these times in the embedded clips.
	strike_at=[.165,.18,.23,.235][idx]
	var speed=[1.88,1.92,1.72,1.56][idx]
	var offset=[.59,1.065,1.065,.94][idx]-speed*strike_at
	hero.enter(kind,[.395,.43,.55,.68][idx],"attack"+str(combo) if idx<3 else "heavy",speed,offset)
	trail.clear()
	last_tip=hero.tip.global_position
	sound.cue("air" if idx<3 else "cleave",1.15-idx*.15)

func control(dt):
	chain-=dt
	parry_cd-=dt
	if not auto_test:
		var v=Input.get_vector("move_left","move_right","move_up","move_down")
		movement=(RIGHT*v.x+DOWN*v.y).limit_length()
		hold=Input.is_action_pressed("heavy_attack") or Input.is_key_pressed(KEY_K)
		if v.length()>.1:started=true
	var h=hero
	if h.mode not in ["free","charge"] and h.age>=h.duration:
		h.enter("free",0.,"idle")
		trail.clear()
	var cancel=h.mode=="charge" or (h.mode=="light" and h.age>strike_at+.075)
	if buffer>0 and (h.mode=="free" or (cancel and queue in ["dash","parry"])):
		match queue:
			"dash":
				if h.cooldown<=0:
					trail.clear()
					dash_dir=movement if movement.length()>.1 else -h.face
					h.enter("dash",.335,"dodge",4.95)
					h.inv=.2
					h.cooldown=.56
					sound.cue("air",.72)
			"parry":
				if parry_cd<=0:
					aim()
					trail.clear()
					h.enter("parry",.4,"block",2.45)
					parry_cd=.48
			"execute":
				var a=closest(true)
				if a and h.position.distance_to(a.position)<3.1:
					h.target=a
					h.inv=.72
					a.enter("bound",1.,"hurt",.46)
					strike("execute")
					h.face=h.position.direction_to(a.position)
			"light":strike("light")
			"charge":
				aim()
				power=0.
				h.enter("charge",1.,"heavy",.68,.37)
		queue=""
	buffer-=dt
	match h.mode:
		"free":
			if movement.length()>.1:
				h.face=h.face.lerp(movement,.44).normalized()
				h.position+=movement*dt*6.65
				h.play("run",1.32)
			else:h.play("idle")
		"charge":
			power=minf(1.,h.age/.87)
			if h.age>.57:h.anim.speed_scale=0.
			flare.position=h.tip.global_position
			flare.light_energy=power*2.6
			if not hold or h.age>1.55:strike("heavy")
		"dash":h.position+=dash_dir*dt*15.*clampf(1.4-h.age*5.,0.,1.)
		"light","heavy","execute":
			if h.age<strike_at:
				var a=h.target if h.mode=="execute" else closest()
				if not a or a.position.distance_to(h.position)>1.52:
					h.position+=h.face*dt*(8. if h.mode=="execute" else 4.5)
	if h.mode!="charge":h.anim.speed_scale=1.
	h.confine()
	h.pose(dt)
	if h.mode in ["light","heavy","execute"]:blade()

func blade():
	var h=hero
	var t=h.tip.global_position
	var b=h.heel.global_position
	var heavy=h.mode!="light"
	var delta=h.age-strike_at
	if delta>=-.112 and delta<.128:
		trail.sweep(b.lerp(t,-.22),t,1. if heavy else .15)
		flare.position=t
		flare.light_energy=maxf(flare.light_energy,3.6 if heavy else 1.45)
	elif delta>=.128:trail.clear()
	if delta>=-.062 and delta<=.09:
		for a in foes+court.urns:
			if a in h.hits:continue
			var pot=a in court.urns
			if not pot and a.life<=0:continue
			if h.mode=="execute" and a!=h.target:continue
			var p=a.position
			var point=Geometry3D.get_closest_point_to_segment(p,Vector3(t.x,0,t.z),Vector3(last_tip.x,0,last_tip.z))
			var near=Geometry3D.get_closest_point_to_segment(p,Vector3(t.x,0,t.z),Vector3(b.x,0,b.z))
			var radius=.69 if pot else (.99 if a.role==3 else .77)
			if minf(p.distance_to(point),p.distance_to(near))>radius and not (h.mode=="execute" and delta>=0):continue
			h.hits.append(a)
			if pot:
				court.urns.erase(a)
				a.queue_free()
				burst(p+Vector3.UP*.6,h.face,Color("e78944"),16)
				sound.cue("dust")
				continue
			hits+=1
			var dmg=[22.,26.,39.][combo-1] if not heavy else 35.+power*68.
			if h.mode=="execute":
				executions+=1
				dmg=280. if a.role==3 else a.maximum
				a.posture=0.
				a.enter("hurt",.7,"hurt",1.4)
				hero.life=minf(hero.maximum,hero.life+23.)
			harm(a,dmg,dmg*(1.14 if heavy else .68),heavy)
			impact(p+Vector3.UP*1.18,h.face,heavy,"iron" if a.role==2 else "flesh")
	last_tip=t

func harm(a,dmg,poise,heavy):
	a.life-=dmg
	a.flash=.095
	a.drift=hero.face*(1. if a.role==3 else (4. if heavy else 1.9))
	if a.life<=0:
		a.enter("dead",1.15,"death",2.1)
		return
	if a.mode in ["broken","bound"]:return
	a.posture+=poise
	if a.posture>=a.limit:
		a.enter("broken",2.65,"stagger" if a.anim.has_animation("stagger") else "hurt",.45)
		sound.cue("iron",.72)
	elif a.role==1 or (heavy and a.role==2):
		a.enter("hurt",.28,"hurt",2.7)

func enemy(a,dt):
	a.tick(dt)
	var d=a.position.distance_to(hero.position)
	var dir=a.position.direction_to(hero.position)
	var elite=a.role==3
	match a.mode:
		"dead":
			if a.age>.64:a.scale=Vector3.ONE*maxf(.01,1.-(a.age-.64)*2.)
			if a.age>=a.duration:
				foes.erase(a)
				a.queue_free()
				return
		"free":
			a.face=dir
			var rush=a.role==2 or (elite and a.count%3==1)
			a.reach=4.6 if rush else (3.3 if elite else 2.12)
			if d<a.reach-.18 and gate<=0 and a.cooldown<=0:
				var wind=.52 if a.role==1 else (.82 if not elite else [.92,.67,.56][a.count%3])
				var clip=("slam" if a.count%3==0 else "swipe") if elite else ("attack" if a.role==1 else "heavy")
				a.enter("wind",wind,clip,(1.55 if clip=="slam" else .49)/wind)
				gate=wind+.31
				sound.cue("dust",.68)
			elif d>(1.65 if a.role==1 else 2.55):
				a.position+=dir*dt*[0.,3.85,2.56,3.12][a.role]
				a.play("run",1.13)
			else:a.play("idle")
		"wind":
			if a.age<a.duration*.53:a.face=dir
			if a.reach>4 and a.duration-a.age<.175:a.position+=a.face*dt*13.
			if a.age>=a.duration:
				a.count+=1
				var slam=elite and a.count%3==1
				a.enter("recover",.76 if not elite else (.38 if a.count%3 else 1.12),"swipe" if elite else "attack",1.7,.41)
				a.cooldown=a.duration+.3
				if slam:
					burst(a.position+a.face*1.75+Vector3.UP*.13,a.face,Color("f48542"),23)
					sound.cue("drum",.59)
				if d<=(3.48 if slam else 2.28) and dir.dot(a.face)>(-.1 if slam else .35):
					incoming(a)
		"recover","hurt","broken","bound":
			if a.age>a.duration:
				if a.mode=="broken":a.posture=0.
				a.enter("free",0.,"idle")
	a.confine()
	a.pose(dt)

func incoming(a):
	if hero.inv>0:return
	if hero.mode=="parry" and hero.age<=.167:
		parries+=1
		hero.inv=.26
		hero.duration=.22
		parry_cd=.19
		harm(a,12.,a.limit*.38,true)
		note="PERFECT PARRY"
		note_time=.6
		impact(hero.position+Vector3.UP*1.45-a.face*.72,-a.face,true,"guard")
		return
	hero.life-=[0.,11.,17.,24.][a.role]
	hero.inv=.66
	hero.flash=.12
	hero.drift=a.face*5.
	hero.enter("hurt",.33,"hurt",2.7)
	trail.clear()
	buffer=0
	impact(hero.position+Vector3.UP,a.face,false,"flesh")
	if hero.life<=0:result="RUDRA FALLS"

func impact(p,dir,heavy,key):
	freeze=.085 if heavy else .048
	kick=dir*(.22 if heavy else .105)
	sound.cue(key,.82 if heavy and key!="guard" else 1.)
	if heavy:sound.cue("drum",.8)
	burst(p,dir,Color("81faff" if key=="guard" else "ffc450"),24 if heavy else 12)
	flare.position=p
	flare.light_energy=5. if heavy else 2.4

func burst(p,dir,col,n):
	for i in n:
		if shrapnel.size()>=100:break
		var v=dir*randf_range(1.,6.)+Vector3(randf_range(-3.,3.),randf_range(.4,5.),randf_range(-3.,3.))
		shrapnel.append([p,v,randf_range(.12,.37),col if i%3 else Color.WHITE])

func debris(dt):
	var m=sparks.multimesh
	for i in range(shrapnel.size()-1,-1,-1):
		var q=shrapnel[i]
		q[2]-=dt
		q[1].y-=dt*17
		q[0]+=q[1]*dt
		if q[2]<0 or q[0].y<0:shrapnel.remove_at(i)
	m.visible_instance_count=shrapnel.size()
	for i in shrapnel.size():
		var q=shrapnel[i]
		m.set_instance_transform(i,Transform3D(Basis.looking_at(q[1])*Basis.from_scale(Vector3(.035,.035,q[2]*1.6)),q[0]))
		m.set_instance_color(i,q[3])

func _physics_process(dt):
	if stopped or result!="":return
	if freeze>0:
		freeze-=dt
		return
	debris(dt)
	flare.light_energy=move_toward(flare.light_energy,0.,dt*32.)
	note_time-=dt
	if intro>0:
		intro-=dt
		foes[0].pose(dt)
		if intro<=0:foes[0].play("idle")
		return
	if auto_test:bot()
	if not started:
		for a in foes+[hero]:a.pose(dt)
		return
	time+=dt
	gate-=dt
	hero.tick(dt)
	control(dt)
	for a in foes.duplicate():
		enemy(a,dt)
		if a.life<=0:continue
		for b in foes+[hero]:
			if b==a or b.life<=0 or b.mode=="dash":continue
			var sep=a.position-b.position
			var gap=(1.43 if a.role==3 else 1.04)-sep.length()
			if gap>0:a.position+=sep.normalized()*gap*.58
		a.confine()
	if foes.is_empty():
		wait-=dt
		if wait<=0:advance()

func camera(dt):
	var p=hero.position
	var target=p*.8+hero.face*.5+Vector3.UP*.7
	var zoom=11.65
	if intro>0:
		var w=smoothstep(0.,.85,intro)*smoothstep(0.,.59,2.65-intro)
		target=target.lerp(foes[0].position+Vector3.UP*1.65,w)
		zoom-=w*4.7
	elif hero.mode=="execute":zoom-=1.8
	elif freeze>0:zoom-=.54
	var k=1.-exp(-dt*7.)
	focus=focus.lerp(target,k)
	cam.size=lerpf(cam.size,zoom,k)
	cam.position=focus+DOWN*17.+Vector3.UP*15.+kick
	cam.look_at(focus+kick)
	kick=kick.lerp(Vector3.ZERO,1.-exp(-dt*21.))

func _process(dt):
	camera(dt)
	hud.queue_redraw()
	if auto_test:measure()

func bot():
	var a=closest()
	if not a:return
	var d=hero.position.distance_to(a.position)
	movement=hero.position.direction_to(a.position) if d>1.9 else Vector3.ZERO
	hold=hero.age<.9
	if hero.mode!="free" or (started and hero.age<.34 and a.mode!="wind"):return
	if a.mode=="broken" and d<3.:push("execute")
	elif a.mode=="wind" and a.duration-a.age<.145:
		if a.count%4==2:
			movement=-hero.face
			push("dash")
		else:push("parry")
	elif d<2.25 and a.mode!="wind":push("light" if int(time)%6<5 else "charge")
	else:started=true

func measure():
	if time>1. and last_frame>0:frames.append((Time.get_ticks_usec()-last_frame)/1000.)
	last_frame=Time.get_ticks_usec()
	if DisplayServer.get_name()!="headless":
		if time>1.2 and not captured.has("Court"):capture("Court")
		if time>2. and trail.line.size()>=8 and freeze>0 and not captured.has("Strike"):capture("Strike")
		if intro>1.1 and intro<1.4 and not captured.has("Bloodmaw"):capture("Bloodmaw")
	if result!="" or time>320.:
		frames.sort()
		print("RUN ",result," seconds ",time," hits ",hits," parries ",parries," executions ",executions," wave ",wave," HP ",hero.life)
		if frames.size()>0 and DisplayServer.get_name()!="headless":
			print("frame ms median ",frames[int(frames.size()*.5)]," p95 ",frames[int(frames.size()*.95)])
		get_tree().quit(0 if result=="THE SANCTUM IS STILL" else 1)

func capture(id):
	captured[id]=true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://"+id+".png")
