extends Node3D

const Fighter=preload("fighter.gd")
const ScriptBook=preload("scripture.gd")
const WAVES=[[[1,1],[2,1],[2,2,1]],[[1,2,1],[2,2,1],[6,1,2]],[[1,2],[2,1,2],[5,6,5]],[[3]]]
var music=preload("music.gd").new()
var sage
var boss
var curtain
var room=0
var phase=1
var state="film"
var scene=""
var line=0
var shot_time=0.
var shot=[]
var goal=Vector3.ZERO
var task=""
var index=0
var travel=0.
var pool=[]
var marks=[]
var souls=0
var seals=0
var peak=0
var blood_lock=0.
var fire_cd=0.
var heat=1.
var elapsed=0.
var stage_time=0.
var tone=0.
var action=false
var beat_timer=0.
var beat_index=0
var beat_hits=0
var tries=0
var prayer_pos=Vector3.ZERO
var pulse
var callout=""
var test_fast=false
var capture_cycle=0
var clock_start=0
var benches=[[],[],[],[],[]]
var records=[]
var chapter_clock=0.
var sample_clock=0.
var frame_num=0
var voice_on=false
var voices=[]
var render_id=""
var call_started=false
var phase_due=false
var defeated=false
var checkpoint_id=0
var seek=0.
var replay=false
var lens=0.
var previous_angle=Vector3.ZERO
var line_ready=false
var measured=[]
var qa_step=0
var qa_frames=0
var last_qa=0
var notes=[]
var goal_age=0.
var input_gap=0.
var timed_hits=0
var dodge_count=0
var marks_hit=0
var swaps=0
var finish_at=0.
var triggered=false
var flame_casts=0
const RIGHT=Vector3(.94,0,-.342)
const DOWN=Vector3(.342,0,.94)
var court=preload("court.gd").new()
var sound=preload("sound.gd").new()
var strokes=preload("brush.gd").new()
var drama=1.
var grade=ShaderMaterial.new()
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
var record=false

func _ready():
	auto_test="--spar" in OS.get_cmdline_user_args() or FileAccess.file_exists("res://bell/preview.flag")
	record=FileAccess.file_exists("res://bell/preview.flag") or "--record" in OS.get_cmdline_user_args()
	test_fast=FileAccess.file_exists("res://bell/preview.flag")
	if test_fast:
		qa_rate(4)
		Engine.max_physics_steps_per_frame=20
	if DisplayServer.get_name()!="headless":
		voices=DisplayServer.tts_get_voices_for_language("en")
	add_child(court)
	add_child(sound)
	add_child(trail)
	add_child(strokes)
	add_child(cam)
	add_child(flare)
	flare.light_color=Color("ff822c")
	flare.omni_range=4.8
	flare.light_energy=0.
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.far=85.
	cam.size=11.65
	cam.current=true
	hero=spawn(0,Vector3(.5,0,2.7))
	hero.face=-DOWN
	hero.pose(.01)
	hero.play("idle")
	var filter=ColorRect.new()
	filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	filter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	filter.material=grade
	grade.shader=preload("grade.gdshader")
	add_child(filter)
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
	sage=spawn(4,Vector3(2,0,1))
	add_child(music)
	curtain=ColorRect.new()
	curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	curtain.color=Color.BLACK
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var checkpoint=int(get_tree().get_meta("bell",0))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):checkpoint=clampi(int(arg.get_slice("=",1)),0,4)
	begin(checkpoint)
	camera(1.)

func spawn(id,p):
	var a=Fighter.new()
	add_child(a)
	a.position=p
	a.setup(id,court)
	return a

func _input(ev):
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode==KEY_V and not voices.is_empty():
			voice_on=not voice_on
			if voice_on and state=="film":speak()
			else:DisplayServer.tts_stop()
		if ev.keycode==KEY_R:
			get_tree().set_meta("bell",0 if ev.shift_pressed or result=="THE LAST BELL" else checkpoint_id)
			get_tree().call_deferred("reload_current_scene")
			return
		if ev.keycode==KEY_ESCAPE:
			stopped=not stopped
			return
	if stopped or result!="":return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if state=="film" and ev.keycode==KEY_ENTER:
			next_line()
			return
		if ev.keycode==KEY_E and state=="seek":
			action=true
			return
	if state not in ["seek","fight","ritual"]:return
	if ev.is_action_pressed("light_attack") or ev.is_action_pressed("heavy_attack") or ev.is_action_pressed("dash"):
		push("light" if ev.is_action_pressed("light_attack") else ("charge" if ev.is_action_pressed("heavy_attack") else "dash"))
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_F,KEY_SHIFT:push("parry")
			KEY_E:push("execute")
			KEY_J:push("light")
			KEY_K:push("charge")
			KEY_Q:push("fire")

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
			"fire":
				if room>0 and heat>=.99 and fire_cd<=0:
					aim()
					h.enter("fire",.72,"cast",2.95,.24)
					h.inv=.36
					heat=0.
					fire_cd=2.8
					trail.clear()
					sound.cue("cleave",.66)
			"dash":
				if h.cooldown<=0:
					trail.clear()
					dodge_count+=1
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
					h.face=h.position.direction_to(a.position)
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
			if not hold or h.age>1.55:
				strike("heavy")
		"dash":h.position+=dash_dir*dt*15.*clampf(1.4-h.age*5.,0.,1.)
		"light","heavy","execute":
			if h.age<strike_at:
				var a=h.target if h.mode=="execute" else closest()
				if not a or a.position.distance_to(h.position)>1.52:
					h.position+=h.face*dt*(8. if h.mode=="execute" else 4.5)
	if h.mode=="fire" and h.age>.26 and not h.active:
		h.active=true
		fire()
	if h.mode!="charge":h.anim.speed_scale=1.
	court.resolve(h)
	h.pose(dt)
	if h.mode in ["light","heavy","execute"]:blade()

func blade():
	var h=hero
	var t=h.tip.global_position
	var b=h.heel.global_position
	var heavy=h.mode!="light"
	var delta=h.age-strike_at
	if delta>=-.112 and delta<.128:
		trail.sweep(b.lerp(t,-.74),t.lerp(b,-.53),1. if heavy else .15)
		flare.position=t
		flare.light_color=Color("ff822c")
		flare.light_energy=maxf(flare.light_energy,3.6 if heavy else 1.45)
	elif delta>=.128:
		trail.mat.set_shader_parameter("fade",1.-smoothstep(.128,.23,delta))
		if delta>.23:trail.clear()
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
				dmg=395. if a.role==3 else 350. if a.role==6 else a.maximum
				a.posture=0.
				a.enter("hurt",.7,"hurt",1.4)
				hero.life=minf(hero.maximum,hero.life+23.)
			var clean=h.mode=="execute" or (h.mode=="heavy" and power>=.8) or a.mode=="broken"
			if a.role==3 and not clean:bleed(a)
			if a.role==3 and clean and h.mode=="heavy":cleanse(a.position,3.5)
			harm(a,dmg,0. if h.mode=="execute" else dmg*(1.14 if heavy else .68),heavy)
			impact(p+Vector3.UP*1.18,h.face,heavy,"iron" if a.role==2 else "flesh")
	last_tip=t

func harm(a,dmg,poise,heavy):
	if a.life<=0:return
	if a.role==3:
		if phase_due or defeated:return
		if phase==1 and a.life-dmg<=a.maximum*.5:
			a.life=a.maximum*.5
			phase_due=true
			return
		if phase==2 and a.life<=dmg:
			defeated=true
			a.life=1.
			return
	a.life-=dmg
	a.reaction=-.087 if heavy else -.045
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
	elif a.role in [1,5] or (heavy and a.role==2):
		a.enter("hurt",.28,"hurt",2.7)

func enemy(a,dt):
	a.tick(dt)
	var d=a.position.distance_to(hero.position)
	var dir=a.position.direction_to(hero.position)
	var elite=a.role in [3,6]
	match a.mode:
		"dead":
			if a.age>.64:a.scale=Vector3.ONE*maxf(.01,1.-(a.age-.64)*2.)
			if a.age>=a.duration:
				foes.erase(a)
				a.queue_free()
				return
		"free":
			a.face=dir
			var rush=a.role in [2,5] or (elite and a.count%3==1)
			a.reach=4.6 if rush else (3.3 if elite else 2.12)
			if d<a.reach-.18 and gate<=0 and a.cooldown<=0:
				var wind=.52 if a.role==1 else (.82 if not elite else [.92,.67,.56][a.count%3])
				var clip=("slam" if a.count%3==0 else "swipe") if elite else ("attack" if a.role==1 else "heavy")
				if a.role==3:
					if phase==2:wind*=.84
					if a.count%3==0:
						fissure(hero.position,wind,1.85)
						if phase==2:
							fissure(hero.position+RIGHT*3.4,wind+.3,1.46)
							fissure(hero.position-RIGHT*3.4,wind+.3,1.46)
					if phase==2 and a.count%3==2:
						clip="heavy"
						var flank=Vector3(a.face.z,0.,-a.face.x)
						for k in range(-2,3):
							fissure(hero.position+flank*float(k)*1.75,wind+.35+.12*abs(k),1.15)
				a.enter("wind",wind,clip,(1.55 if clip=="slam" else .49)/wind)
				gate=wind+.31
				sound.cue("dust",.68)
			elif d>(1.65 if a.role==1 else 2.55):
				a.position+=dir*dt*[0.,3.85,2.56,3.12,0.,4.2,2.9][a.role]
				a.play("run",1.13)
			else:a.play("idle")
		"wind":
			if a.age<a.duration*.53:a.face=dir
			if a.reach>4 and a.duration-a.age<.175:a.position+=a.face*dt*13.
			if a.age>=a.duration:
				a.count+=1
				var slam=elite and a.count%3==1
				a.enter("recover",.76 if not elite else (.38 if a.count%3 else 1.12),"swipe" if elite else "attack",1.7,.41)
				a.cooldown=a.duration+(.1 if phase==2 else .3)
				if slam:
					burst(a.position+a.face*1.75+Vector3.UP*.13,a.face,Color("f48542"),23)
					sound.cue("drum",.59)
				if d<=(3.48 if slam else 2.28) and dir.dot(a.face)>(-.1 if slam else .35):
					incoming(a)
		"recover","hurt","broken","bound":
			if a.age>a.duration:
				if a.mode=="broken":a.posture=0.
				a.enter("free",0.,"idle")
	court.resolve(a)
	a.pose(dt)

func incoming(a):
	if hero.inv>0:return
	if hero.mode=="parry" and hero.age<=.167:
		parries+=1
		heat=minf(1.,heat+.5)
		cleanse(hero.position,2.9)
		hero.life=minf(hero.maximum,hero.life+8.)
		hero.inv=.26
		hero.duration=.22
		parry_cd=.19
		harm(a,64. if a.role==3 else 12.,a.limit*(.23 if a.role==3 else .32),true)
		note="PERFECT PARRY"
		note_time=.6
		impact(hero.position+Vector3.UP*1.45-a.face*.72,-a.face,true,"guard")
		return
	hero.life-=[0.,11.,17.,24.,0.,10.,19.][a.role]
	hero.inv=.66
	hero.flash=.12
	hero.drift=a.face*5.
	hero.enter("hurt",.33,"hurt",2.7)
	trail.clear()
	buffer=0
	impact(hero.position+Vector3.UP,a.face,false,"flesh")
	if hero.life<=0:result="RUDRA FALLS"

func impact(p,dir,heavy,key):
	freeze=.115 if hero.mode=="execute" else (.085 if heavy else .048)
	if hero.mode!="fire":strokes.mark(p,dir,key,1.53 if heavy else 1.14)
	kick=dir*(.22 if heavy else .105)
	sound.cue(key,.82 if heavy and key!="guard" else 1.)
	if heavy:sound.cue("drum",.8)
	burst(p,dir,Color("81faff" if key=="guard" else "ffc450"),24 if heavy else 12)
	flare.position=p
	flare.light_color=Color("53dcff" if key=="guard" and hero.mode!="fire" else "ff923c")
	flare.light_energy=6. if heavy else 3.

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


func begin(cp):
	checkpoint_id=cp
	room=mini(cp,3)
	phase=2 if cp==4 else 1
	wave=-1
	index=0
	if court.chapter!=room:
		court.queue_free()
		court=preload("court.gd").new()
		court.chapter=room
		add_child(court)
	hero.position=Vector3(.35,0,3.6)
	hero.face=Vector3.FORWARD
	hero.life=hero.maximum
	heat=1.
	sage.position=Vector3(2.1,0,1.6)
	sage.face=sage.position.direction_to(hero.position)
	sage.visible=true
	if room==3:
		boss=spawn(3,Vector3(0,0,-3.6))
		foes.append(boss)
		boss.face=Vector3.BACK
		sage.position=Vector3(-3,0,3.)
		if phase==2:boss.life=boss.maximum*.5
	music.change(0)
	film(["arrival","furnace","records","wrath","red"][cp])
	print("CHECKPOINT ",cp," time ",elapsed)

func film(id):
	state="film"
	scene=id
	line=-1
	queue=""
	buffer=0.
	hero.flash=0.
	hero.enter("free",0.,"idle")
	hero.anim.speed_scale=1.
	hero.drift=Vector3.ZERO
	trail.clear()
	flare.light_energy=0.
	shrapnel.clear()
	debris(0.)
	music.duck=true
	if id in ["promise","proof","mercy"]:
		hero.position=Vector3(-1.,0,1.65)
		sage.position=Vector3(1.24,0,.26)
		hero.face=hero.position.direction_to(sage.position)
		sage.face=-hero.face
		sage.visible=true
	if id in ["mercy","red"]:
		for a in foes.duplicate():
			if a!=boss:
				foes.erase(a)
				a.queue_free()
		remove_effects()
		boss.enter("free",0.,"idle")
		boss.position=Vector3(0,0,-2.8)
		boss.face=Vector3.BACK
		boss.flash=0.
		boss.posture=0.
		boss.drift=Vector3.ZERO
		boss.cooldown=1.
		hero.position=Vector3(-.6,0,2.8)
		hero.face=Vector3.FORWARD
		if id=="red":hero.life=hero.maximum
	if id=="mercy":music.change(-1)
	next_line()

func next_line():
	line+=1
	shot_time=0.
	if voice_on:DisplayServer.tts_stop()
	hero.weapon.visible=true
	if line>=ScriptBook.SCENES[scene].size():
		music.duck=false
		hero.inv=1.15
		hero.enter("free",0.,"idle")
		match scene:
			"arrival","furnace","manifest0","manifest1","manifest2":
				sage.visible=false
				advance()
			"promise","proof":
				task_at(Vector3(0,0,-5.9),"Cross the threshold")
			"records":stone_task()
			"wrath","red":
				sage.visible=false
				state="fight"
				boss.enter("free",0.,"idle")
				boss.cooldown=1.1
				music.change(2 if phase==1 else 3)
				say("Blood becomes flesh   •   Q burns wounds   •   F deflects",6.)
			"mercy":
				state="end"
				result="THE LAST BELL"
				finish_at=elapsed
		return
	shot=ScriptBook.SCENES[scene][line]
	# Exclude foreground geometry for isolated portrait inserts.
	hero.weapon.visible=shot[0] not in ["face","relic","low","boss"] and not (shot[0]=="shoulder" and room!=3)
	if voice_on:speak()
	match shot[4]:
		"bell":sound.cue("bell")
		"turn":hero.play("idle",.86,.15,true)
		"cast","gift":sage.play("cast",.59,0.,true)
		"look":sage.play("walk",.54,0.,true)
		"dark":sound.cue("drum",.43)
		"knock":
			music.change(4)
			for i in [0.,.33,.66,1.61]:
				get_tree().create_timer(i).timeout.connect(knock)
		"roar","heavy":
			boss.play(shot[4],.8,0.,true)
			sound.cue("drum",.61)
		"kneel":boss.play("stagger",.32,0.,true)
	if shot[4]=="gift":
		heat=1.
		burst(sage.position+Vector3.UP,hero.face,Color("64f4ff"),25)
		sound.cue("guard",.58)
	if shot[4]=="gift":sage.play("cast",.7)
	else:sage.play("walk" if shot[4] in ["look","cast"] else "idle",.38)
	if shot[4]!="turn":hero.play("idle")
	if scene=="mercy" and line>=2:boss.anim.speed_scale=0.

func knock():
	if state=="film":sound.cue("drum",1.45)

func task_at(p,title):
	state="seek"
	goal=p
	task=title
	goal_age=0.
	action=false
	music.change(0)
	queue=""
	buffer=0.

func stone_task():
	task_at(court.markers[index],["Read the first crossing","Read the second crossing","Turn the last stone"][index])

func interact():
	if hero.position.distance_to(goal)>2.37:
		say("Move closer to the gold marker",1.2)
		return
	if task=="Find Savitri":
		film("promise")
	elif task=="Cross the threshold":
		state="cross"
		travel=0.
		hero.face=Vector3.FORWARD
		hero.enter("free",0.,"run",.95)
		trail.clear()
		sound.cue("bell",.75)
	elif room==1:
		state="ritual"
		beat_timer=2.65
		beat_index=0
		beat_hits=0
		tries=0
		sound.cue("bell",.65)
		music.change(-1)
		pulse=symbol(goal,.38,Color("ffd262"))
		prayer_pos=hero.position
		hero.enter("free",0.,"idle")
		hero.face=hero.position.direction_to(goal)
	elif room==2:
		manifest()

func release():
		pulse.queue_free()
		court.runes[index].light_color=Color("8cffff")
		court.runes[index].light_energy=4.3
		sound.cue("bell",1.+.18*index)
		burst(goal+Vector3.UP,Vector3.UP,Color("69ddff"),22)
		index+=1
		if index==3:task_at(Vector3(0,0,-5.9),"Cross the threshold")
		else:advance()
	
func manifest():
	sound.cue("bell",.81+.14*index)
	court.runes[index].light_energy=.1
	hero.face=hero.position.direction_to(goal)
	sage.visible=true
	sage.position=hero.position+hero.face.cross(Vector3.UP)*1.85
	sage.face=sage.position.direction_to(hero.position)
	film("manifest"+str(index))
	index+=1

func advance():
	wave+=1
	state="fight"
	music.change(1)
	wait=1.25
	gate=.55
	hero.life=minf(hero.maximum,hero.life+36.)
	for i in WAVES[room][wave].size():
		var p=[Vector3(-3,0,-3.9),Vector3(3,0,-3.25),Vector3(-5,0,1.5)][i]
		if p.distance_to(hero.position)<3:p=-p
		var a=spawn(WAVES[room][wave][i],p)
		a.cooldown=.7+i*.4
		a.face=p.direction_to(hero.position)
		a.pose(.01)
		foes.append(a)
		burst(p,Vector3.UP,Color("ffd077"),9)
	if room==1:say(["Break the first watch","The furnace wakes   •   Leave the marked floor","The last chain   •   Deflect the keeper"][wave],3.4)
	if room==0 and wave==0:say("J   Strike     K   Hold heavy     Space   Dodge     F   Deflect",6.)

func clear_wave():
	if room==0:
		if wave<2:advance()
		else:
			sage.visible=true
			sage.position=Vector3(1.2,0,-4.65)
			task_at(sage.position,"Find Savitri")
	elif room==1:task_at(court.markers[index],"Unbind the bell")
	elif room==2:
		if index==3:film("proof")
		else:stone_task()

func say(txt,t):
	note=txt
	note_time=t

func symbol(p,r,color):
	var obj=MeshInstance3D.new()
	obj.mesh=PlaneMesh.new()
	obj.scale=Vector3(r,1,r)
	obj.position=p+Vector3.UP*.071
	obj.cast_shadow=0
	var m=ShaderMaterial.new()
	m.shader=preload("aura.gdshader")
	m.set_shader_parameter("pigment",color)
	obj.material_override=m
	add_child(obj)
	return obj

func bleed(a):
	if blood_lock>0:return
	blood_lock=1.45
	if pool.size()+copies()>=2:return
	var p=a.position+hero.face.rotated(Vector3.UP,1.35 if souls%2 else -1.35)*2.
	p.x=clampf(p.x,-7.,7.)
	p.z=clampf(p.z,-5.6,5.6)
	pool.append([symbol(p,1.08,Color("ff1635")),1.85])
	strokes.mark(p,hero.face,"pool",.72)
	souls+=1
	sound.cue("dust",.52)
	if souls<=2:say("Blood is stirring   •   Q near the wound or deflect",2.4)

func copies():
	var n=0
	for a in foes:
		if a.role==5:n+=1
	return n

func cleanse(p,r):
	for q in pool.duplicate():
		if q[0].position.distance_to(p)<=r:
			burst(q[0].position,Vector3.UP,Color("fdc475"),12)
			pool.erase(q)
			q[0].queue_free()
			seals+=1

func fire():
	strokes.mark(hero.position,hero.face,"fire",3.1)
	flame_casts+=1
	cleanse(hero.position,5.25)
	for a in foes.duplicate():
		if a.life>0 and hero.position.distance_to(a.position)<5.25:
			harm(a,180. if a.role==5 else 128.,142.,true)
			burst(a.position+Vector3.UP,a.position.direction_to(hero.position),Color("ff7133"),13)
	impact(hero.position+Vector3.UP,hero.face,true,"guard")
	for i in 7:
		var d=hero.face.rotated(Vector3.UP,(i-3)*.24)
		burst(hero.position+Vector3.UP*.5+d*1.18,d,Color("ff982e"),7)
	flare.light_energy=8.

func fissure(p,delay,r):
	marks.append([symbol(p,r,Color("ff5b22")),delay,r,delay])

func remove_effects():
	for q in marks+pool:q[0].queue_free()
	marks.clear()
	pool.clear()

func hazards(dt):
	blood_lock-=dt
	if room==1 and wave>=1 and state=="fight":
		tone-=dt
		if tone<=0:
			tone=5.5
			fissure(hero.position,1.22,1.6)
	for q in marks.duplicate():
		q[1]-=dt
		q[0].material_override.set_shader_parameter("rise",1.-q[1]/q[3])
		if q[1]<=0:
			var p=q[0].position
			burst(p,Vector3.UP,Color("ff6231"),21)
			sound.cue("drum",.85)
			if hero.position.distance_to(p)<q[2]*.81 and hero.inv<=0 and hero.mode!="parry":
				hero.life-=18.
				hero.inv=.52
				hero.flash=.09
				marks_hit+=1
				if hero.life<=0:result="RUDRA FALLS"
			q[0].queue_free()
			marks.erase(q)
	for q in pool.duplicate():
		q[1]-=dt
		q[0].material_override.set_shader_parameter("rise",1.-q[1]/1.85)
		if q[1]<=0:
			var p=q[0].position
			p.y=0
			var a=spawn(5,p)
			a.cooldown=1.1
			a.face=p.direction_to(hero.position)
			foes.append(a)
			pool.erase(q)
			q[0].queue_free()
			burst(p,Vector3.UP,Color("fd2243"),18)
			peak=maxi(peak,copies())
			assert(peak<=2)


func _physics_process(dt):
	if stopped or result!="":return
	drama=move_toward(drama,1. if state=="film" else 0.,dt*2.)
	grade.set_shader_parameter("drama",drama)
	hero.portrait=drama
	sage.portrait=drama
	hero.charge=power if hero.mode=="charge" else 0.
	if is_instance_valid(boss):
		boss.portrait=drama
		boss.rage=1. if phase==2 else 0.
	strokes.advance(dt*.38 if freeze>0 else dt)
	elapsed+=dt
	if freeze>0:
		freeze-=dt
		return
	debris(dt)
	flare.light_energy=move_toward(flare.light_energy,0.,dt*32.)
	note_time-=dt
	curtain.color.a=move_toward(curtain.color.a,0.,dt*1.8)
	if state=="film":
		shot_time+=dt
		hero.nod=.05*sin(shot_time*4.) if shot[1]=="RUDRA" else 0.
		sage.nod=.065*sin(shot_time*3.) if shot[1]=="SAVITRI" else 0.
		if is_instance_valid(boss):
			if scene=="red" and line==0:
				boss.rage=smoothstep(.35,3.4,shot_time)
				if shot_time>=2. and shot_time-dt<2.:
					strokes.mark(boss.position,boss.face,"wrath",2.95)
					sound.cue("drum",.44)
					burst(boss.position+Vector3.UP,boss.face,Color("ff163c"),43)
			if scene=="mercy":boss.rage=1.-smoothstep(0.,4.,shot_time) if line==0 else 0.
		hero.pose(dt)
		sage.pose(dt)
		if is_instance_valid(boss):boss.pose(dt)
		court.key_light.light_energy=lerpf(court.key_light.light_energy,.12 if shot[4]=="dark" else .92,dt*4.)
		if shot_time>=shot[3]:next_line()
		return
	if state=="cross":
		travel+=dt
		hero.position.x=move_toward(hero.position.x,0.,dt*3.)
		hero.position.z-=dt*3.25
		hero.pose(dt)
		curtain.color.a=smoothstep(.85,1.8,travel)
		if travel>1.85:begin(room+1)
		return
	if phase_due or defeated:
		phase_due=false
		if defeated:
			defeated=false
			film("mercy")
		else:
			phase=2
			checkpoint_id=4
			music.change(3)
			film("red")
		return
	time+=dt
	goal_age+=dt
	fire_cd-=dt
	if room>0:heat=minf(1.,heat+dt*.065)
	if auto_test:bot(dt)
	gate-=dt
	hero.tick(dt)
	control(dt)
	if sage.visible:
		sage.face=sage.position.direction_to(hero.position)
		sage.pose(dt)
	if state=="ritual":
		chant(dt)
		return
	if state=="seek":
		if action:
			action=false
			interact()
		return
	hazards(dt)
	for a in foes.duplicate():
		enemy(a,dt)
		if a.life<=0:continue
		for b in foes+[hero]:
			if b==a or b.life<=0 or b.mode=="dash":continue
			var sep=a.position-b.position
			var gap=(1.54 if a.role==3 else 1.08)-sep.length()
			if gap>0:a.position+=sep.normalized()*gap*.58
		court.resolve(a)
	if foes.is_empty() and room!=3:
		wait-=dt
		if wait<=0:
			remove_effects()
			clear_wave()

func camera(dt):
	var target=hero.position*.76+hero.face*.45+Vector3.UP*.75
	var distance=20.5
	var fov=30.8
	var offset=(DOWN*17.+Vector3.UP*15.).normalized()*distance
	var origin=target+offset
	var k=1.-exp(-dt*7.8)
	if state=="film":
		var f=shot_time/shot[3]
		var lead=hero.position
		var other=sage.position
		var antagonist=Vector3(0,0,-3.6) if not is_instance_valid(boss) else boss.position
		var gaze=lead.direction_to(other)
		var side=gaze.cross(Vector3.UP)
		var anchor=(lead+other)*.5
		fov=42.
		match shot[0]:
			"relic":
				target=goal+Vector3.UP*.89
				origin=target+Vector3(-1.45,1.15,2.6-f*.44)
			"vista":
				target=Vector3(0,1.18,-1.85)
				origin=Vector3(-6.+f*3.,9.-f*2.,12.)
			"face":
				target=other+Vector3.UP*1.37
				origin=target-gaze*(2.38-.26*f)+side*1.26+Vector3.UP*.27
			"reverse":
				target=lead+Vector3.UP*1.53
				origin=target+hero.face*(3.5-f*.41)+hero.face.cross(Vector3.UP)*1.4+Vector3.UP*.12
			"two","water":
				target=anchor+Vector3.UP*1.06
				origin=target+side*(5.9-f*.62)+Vector3.UP*(2.7 if shot[0]=="water" else .8)
			"low":
				target=antagonist+Vector3.UP*2.02
				origin=antagonist+Vector3(-2.6+f*.9,.56,5.75)
				fov=49.
			"boss":
				target=antagonist+Vector3.UP*2.6
				origin=target+Vector3(1.8,.15,4.65-f*.75)
			"shoulder":
				var look=antagonist if room==3 else other
				var axis=lead.direction_to(look)
				target=look+Vector3.UP*(1.86 if room==3 else 1.35)
				if room!=3:target+=axis.cross(Vector3.UP)*.25
				origin=lead-axis*1.16+axis.cross(Vector3.UP)*.76+Vector3.UP*1.91
				fov=53.
			_:
				target=Vector3(0,1.5,-1.2)
				origin=Vector3(5.-f,3.9,8.6)
		k=1.-exp(-dt*5.4)
		if shot_time<.035 and line>0:k=1.
	else:
		if hero.mode=="execute":fov-=3.7
		elif freeze>0:fov-=1.45
		if room==3 and is_instance_valid(boss):
			target=target.lerp(boss.position+Vector3.UP*1.45,.23)
			origin=target+offset
			fov+=2.4
	if dt>.9:k=1.
	focus=focus.lerp(target,k)
	cam.fov=lerpf(cam.fov,fov,k)
	cam.position=cam.position.lerp(origin+kick,k)
	if cam.position.distance_to(focus+kick)>.02:cam.look_at(focus+kick)
	kick=kick.lerp(Vector3.ZERO,1.-exp(-dt*21.))

func _process(dt):
	if not stopped:camera(dt)
	hud.queue_redraw()
	if auto_test:measure()
	if record and DisplayServer.get_name()!="headless":capture()

func speak():
	DisplayServer.tts_stop()
	if shot[1]=="":return
	var slot=["RUDRA","SAVITRI","VRIKODARA","THE LISTENER"].find(shot[1])
	if slot<0:return
	var pitch=[.91,1.06,.72,.81][slot]
	DisplayServer.tts_speak(shot[2],voices[slot%voices.size()],78,pitch,1.04)

func chant(dt):
	hero.position=prayer_pos
	beat_timer-=dt
	var window=.2+minf(.22,tries*.04)
	var d=clampf(beat_timer/1.55,0.,1.)
	pulse.position=goal.lerp(hero.position,1.-d)+Vector3.UP*(1.2+sin(d*PI)*.9)
	pulse.material_override.set_shader_parameter("rise",1.-d)
	if beat_timer<=0:
		if hero.mode=="parry" and hero.age<=window:
			beat_hits+=1
			burst(hero.position+Vector3.UP,hero.face,gold_color(),18)
			sound.cue("guard",.88)
		else:sound.cue("dust")
		beat_index+=1
		if beat_index==4:
			if beat_hits>=maxi(1,3-tries):
				release()
				return
			tries+=1
			beat_index=0
			beat_hits=0
			say("Deflect as the spark reaches you",1.8)
		beat_timer=[2.6,1.55,1.55,2.85][beat_index]-.12*index
		sound.cue("bell",.62+.14*beat_index)

func gold_color():
	return Color("ffe694")

func bot(dt):
	if state=="ritual":
		movement=Vector3.ZERO
		if beat_timer<=.135 and hero.mode=="free":push("parry")
		return
	if state=="seek":
		movement=hero.position.direction_to(goal)
		if hero.position.distance_to(goal)<1.85:
			movement=Vector3.ZERO
			if goal_age>4.5:action=true
		return
	var a=closest()
	if not a:
		movement=Vector3.ZERO
		return
	var d=hero.position.distance_to(a.position)
	
	movement=hero.position.direction_to(a.position) if d>1.85 else Vector3.ZERO
	hold=hero.age<.92
	if hero.mode not in ["free","charge"]:return
	for e in foes:
		if e.mode=="wind" and e.duration-e.age<.14 and e.position.distance_to(hero.position)<4.8:
			if e.count%5==3:
				movement=-e.face
				push("dash")
			else:push("parry")
			return
	if hero.mode!="free" or hero.age<.35:return
	if a.mode=="broken" and d<3.:push("execute")
	elif room>0 and heat>=.99 and d<4 and (room!=3 or copies()>0 or (pool.size()>0 and souls%3==0)):push("fire")
	elif d<2.25 and a.mode!="wind":push("light" if int(time)%9!=4 else "charge")

func measure():
	if elapsed>1. and last_frame>0:frames.append((Time.get_ticks_usec()-last_frame)/1000.)
	last_frame=Time.get_ticks_usec()
	if result!="" or elapsed>1050.:
		frames.sort()
		print("RUN ",result," seconds ",elapsed," active ",time," hits ",hits," parries ",parries," executions ",executions," room ",room," wave ",wave," HP ",hero.life," wounds ",souls," sealed ",seals," copies ",peak," dashes ",dodge_count," fire ",flame_casts," state ",state)
		if frames.size()>0 and DisplayServer.get_name()!="headless":print("frame ms median ",frames[int(frames.size()*.5)]," p95 ",frames[int(frames.size()*.95)])
		get_tree().quit(0 if result=="THE LAST BELL" else 1)

func qa_rate(factor:int):
	Engine.physics_ticks_per_second=60*factor
	Engine.time_scale=float(factor)

func capture():
	var stamp=Time.get_ticks_usec()
	var section=room+phase-1
	var bench=benches[section]
	if test_fast and state=="fight" and section in [0,3,4] and bench.size()<520:
		if bench.is_empty():qa_rate(1)
		bench.append(stamp)
		if bench.size()==520:
			var f=FileAccess.open("user://bench%d.json"%section,FileAccess.WRITE)
			f.store_string(JSON.stringify(bench))
			f.close()
			qa_rate(4)
		return
	if test_fast and room==3 and phase==1 and state=="fight" and frame_num<180:
		qa_rate(1)
		if stamp-last_qa>46000:
			last_qa=stamp
			frame_num+=1
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("user://play%04d.jpg"%frame_num,.9)
			if frame_num>=180:qa_rate(4)
			return
	var id=""
	if state=="ritual":id="bell"+str(index)
	elif state=="film" and shot_time>1.68:id=scene+str(line)
	elif state=="fight" and freeze>0 and trail.line.size()>5:id="strike"+str(room)+"_"+str(phase)
	elif state=="fight" and copies()>0:id="echo"+str(phase)
	elif state=="seek":id="search"+str(room)
	if id=="" or captured.has(id):return
	captured[id]=true
	await RenderingServer.frame_post_draw
	var folder=ProjectSettings.globalize_path("user://")
	get_viewport().get_texture().get_image().save_png(folder+id+".png")

