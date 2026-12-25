extends Node3D

const MODELS=["rudra_hero","enemy_ghoul","enemy_ironmaw_gladiator","boss_vrikodara","npc_savitri","boss_vrikodara","enemy_bloodmaw_brute"]
var role:int
var life:float
var maximum:float
var posture:=0.
var limit:float
var mode:="free"
var age:=0.
var duration:=0.
var cooldown:=0.
var inv:=0.
var face:=Vector3.FORWARD
var mats=[]
var anim:AnimationPlayer
var skeleton:Skeleton3D
var rig:Node3D
var weapon:Node3D
var hand:int
var echo=false
var cast_id=0
var aim_point=Vector3.ZERO
var phase_speed=1.0
var tip:Node3D
var heel:Node3D
var active:bool=false
var hits=[]
var flash:=0.
var drift:=Vector3.ZERO
var count:=0
var reach:=0.
var target:Node3D
var tell:MeshInstance3D
var marker:StandardMaterial3D

func setup(id,world):
	role=id
	maximum=[300.,250.,425.,10200.,1.,110.,1260.][id]
	life=maximum
	limit=[1.,170.,248.,640.,1.,84.,410.][id]
	rig=load("res://assets/models/"+MODELS[id]+".glb").instantiate()
	add_child(rig)
	rig.scale=Vector3.ONE*[1.16,1.,1.16,1.58,1.1,.94,1.35][id]
	anim=rig.find_children("*","AnimationPlayer")[0]
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton=rig.find_children("*","Skeleton3D")[0]
	hand=skeleton.find_bone("mixamorig_RightHand")
	for c in [("walk" if id==4 else "run"),"idle"]: anim.get_animation(c).loop_mode=Animation.LOOP_LINEAR
	paint(rig)
	var radius=[1.65,1.5,1.8,3.8,1.6,1.8,3.][id]
	world.veil(self,Vector3.UP*.044,Vector2(radius,radius*.83),0)
	if id==0:
		weapon=preload("res://assets/models/parashu_weapon.glb").instantiate()
		add_child(weapon)
		paint(weapon)
		tip=weapon.find_child("Socket_BladeTip",true,false)
		heel=weapon.find_child("Socket_BladeRoot",true,false)
	else:
		tell=MeshInstance3D.new()
		tell.mesh=BoxMesh.new()
		marker=StandardMaterial3D.new()
		marker.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		tell.material_override=marker
		tell.cast_shadow=0
		tell.visible=false
		add_child(tell)
	if id in [3,5]:
		weapon=preload("res://assets/models/mace_embermaw.glb").instantiate()
		add_child(weapon)
		paint(weapon)
	play("idle")
	pose(.01)

func paint(node):
	for m in node.find_children("*","MeshInstance3D"):
		for i in m.mesh.get_surface_count():
			var mat=ShaderMaterial.new()
			mat.shader=preload("ink.gdshader")
			mat.set_shader_parameter("shade",1. if role==5 else 0.)
			mat.set_shader_parameter("paint",m.get_active_material(i).albedo_texture)
			mat.set_shader_parameter("edge",Color(["ffe19b","80dad4","d19abe","ff642d","87fafa","ff0024","e77733"][role]))
			mat.set_shader_parameter("lift",[1.35,.9,.96,1.03,1.22,.58,.97][role])
			m.set_surface_override_material(i,mat)
			mats.append(mat)

func play(c:String,speed:=1.,start:=0.,restart:=false):
	if anim.current_animation==c and not restart:return
	if not anim.has_animation(c):c="idle"
	anim.play(c,.085,speed)
	if start>0:anim.seek(start,true)

func enter(s:String,time:float,clip:String,speed:=1.,start:=0.):
	mode=s
	age=0.
	duration=time
	active=false
	hits.clear()
	play(clip,speed,start,true)
	if tell:tell.visible=false

func pose(dt):
	rotation.y=atan2(face.x,face.z)
	anim.advance(dt)
	if weapon:
		skeleton.force_update_all_bone_transforms()
		var grip=skeleton.global_transform*skeleton.get_bone_global_pose(hand)
		weapon.global_transform=Transform3D(grip.basis.orthonormalized()*Basis.from_euler(Vector3(1.48,0,.26)) * (1.92 if role==3 else 1.12 if role==5 else 1.),grip.origin)
	var warning=0.
	if mode=="wind":
		var f=age/duration
		warning=.12+f*f*.8
		tell.visible=true
		tell.scale=Vector3(.052+f*.07,.018,reach*f+.01)
		tell.position=Vector3(0,.062,reach*f*.5)
		marker.albedo_color=Color("ffdc74" if duration-age<.17 else "ed483e")
	for m in mats:
		m.set_shader_parameter("flash",clampf(flash*9.,0.,.78))
		m.set_shader_parameter("warn",warning)

func tick(dt):
	age+=dt
	flash=maxf(0,flash-dt)
	inv=maxf(0,inv-dt)
	cooldown=maxf(0,cooldown-dt)
	position+=drift*dt
	drift=drift.move_toward(Vector3.ZERO,dt*24.)

func confine():
	position.x=clampf(position.x,-7.7,7.7)
	position.z=clampf(position.z,-6.15,6.15)
