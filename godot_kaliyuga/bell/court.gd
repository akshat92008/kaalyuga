extends Node3D

const SLATE = "48505a"
const BASALT = "272936"
const SAND = "90725c"
const BRASS = "c99350"
const DARK = "443541"
var chapter=0
var markers=[]
var runes=[]
var key_light
var groups := {}
var lamps := []
var fog := []
var urns := []
var clock := 0.
var stone := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()

func part(p:Vector3, dims:Vector3, color:String, sides:=0, rot:=Vector3.ZERO):
	var c=Color(color)
	c.a=1. if color==BRASS else 0.
	if not groups.has(sides): groups[sides]=[]
	groups[sides].append([Transform3D(Basis.from_euler(rot)*Basis.from_scale(dims),p),c])

func bake():
	for sides in groups:
		var mesh:Mesh=BoxMesh.new()
		if sides:
			mesh=CylinderMesh.new()
			mesh.radial_segments=sides
			mesh.rings=0
			mesh.height=1.
			mesh.top_radius=.5
			mesh.bottom_radius=.5
		var m=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.use_colors=true
		m.mesh=mesh
		m.instance_count=groups[sides].size()
		for i in m.instance_count:
			m.set_instance_transform(i,groups[sides][i][0])
			m.set_instance_color(i,groups[sides][i][1])
		var node=MultiMeshInstance3D.new()
		node.multimesh=m
		node.material_override=stone
		add_child(node)
	groups.clear()

func veil(parent,p:Vector3,dims:Vector2,kind:int):
	var face=MeshInstance3D.new()
	var quad=QuadMesh.new()
	quad.size=dims
	face.mesh=quad
	face.position=p
	if kind!=2: face.rotation.x=-PI/2
	var mat=ShaderMaterial.new()
	mat.shader=preload("atmosphere.gdshader")
	mat.set_shader_parameter("kind",kind)
	face.material_override=mat
	face.cast_shadow=0
	parent.add_child(face)
	return face

func column(p:Vector3):
	part(p+Vector3.UP*3.65,Vector3(1.38,7.3,1.38),SLATE,12)
	for row in [[.2,2.32,.4,BASALT],[.51,2.1,.22,SAND],[.68,1.89,.12,BRASS],[.91,1.74,.38,DARK],[1.18,1.62,.16,SAND],[1.35,1.55,.09,BRASS],[4.94,1.58,.14,BRASS],[5.24,1.82,.44,DARK],[5.58,2.,.22,SAND],[5.8,2.24,.15,BRASS],[6.14,2.48,.52,SLATE]]:
		part(p+Vector3.UP*row[0],Vector3(row[1],row[2],row[1]),row[3],8 if row[0]>.6 else 0)
	for height in [6.6,6.84,7.15,7.49]:
		var w=2.52 if height>7. else 2.12
		part(p+Vector3.UP*height,Vector3(w,.28,w),BRASS if height==6.84 else BASALT,8)
	for i in 12:
		var a=i*TAU/12.
		var off=Vector3(sin(a),0,cos(a))*.688
		part(p+off+Vector3.UP*3.16,Vector3(.14,3.34,.07),BASALT,0,Vector3(0,a,0))
		part(p+off+Vector3.UP*2.05,Vector3(.25,.52,.095),BRASS,4,Vector3(0,a,0))
	veil(self,p+Vector3.UP*.026,Vector2(4.2,4.2),0)

func lotus(center:Vector3,r:float,vertical:bool):
	var base=Basis(Vector3.RIGHT,PI/2 if vertical else 0.)
	for n in [12,24]:
		for i in n:
			var b=base*Basis(Vector3.UP,i*TAU/n)
			for side in [-1,1]:
				var v=Vector3(side*.074,0,.49 if n==12 else .84)*r
				part(center+b*v,Vector3(.034,.026,.44 if n==12 else .32)*r,BRASS,0,(b*Basis(Vector3.UP,side*.41)).get_euler())
	for radius in [.23,.71,1.06]:
		for i in 64:
			var b=base*Basis(Vector3.UP,i*TAU/64.)
			part(center+b.z*radius*r,Vector3(.1*radius,.018,.022)*r,BRASS,0,b.get_euler())

func lamp(p):
	for layer in [[.16,.85,.32],[.47,.46,.39],[.77,.78,.23],[.94,1.05,.14]]:
		part(p+Vector3.UP*layer[0],Vector3(layer[1],layer[2],layer[1]),BRASS,10)
	var l=OmniLight3D.new()
	l.light_color=Color("ffb363")
	l.omni_range=5.3
	l.position=p+Vector3.UP*1.48
	add_child(l)
	var flame=veil(self,l.position-Vector3.UP*.14,Vector2(1.15,1.84),2)
	flame.rotation.y=.34
	lamps.append([l,flame])

func jar(p):
	var node=Node3D.new()
	node.position=p
	add_child(node)
	for row in [[.14,.48,.28],[.42,.72,.34],[.66,.58,.14],[.82,.3,.18],[.93,.46,.08]]:
		var obj=MeshInstance3D.new()
		var pot=CylinderMesh.new()
		pot.height=row[2]
		pot.top_radius=row[1]*.5
		pot.bottom_radius=row[1]*.43
		pot.radial_segments=10
		obj.mesh=pot
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(BRASS if row[0]>.9 else "75342a")
		obj.material_override=mat
		obj.position.y=row[0]
		node.add_child(obj)
	veil(node,Vector3.UP*.028,Vector2(1.4,1.4),0)
	urns.append(node)

func _ready():
	rng.seed=134
	stone.shader=preload("stone.gdshader")
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	var e=env.environment
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("101421")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("a4b8de")
	e.ambient_light_energy=.32
	add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-34,147,0)
	sun.light_color=Color("d8e9ff")
	sun.light_energy=.87
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=46
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	key_light=sun
	sun.light_color=Color(["97cfea","ffe1be","b6d3cb","e2b6ce"][chapter])
	e.background_color=Color(["0a1922","150e1a","0c1c1e","180a19"][chapter])
	e.glow_enabled=true
	e.glow_intensity=.56
	e.glow_strength=1.
	e.glow_hdr_threshold=1.12
	e.glow_bloom=0.
	e.fog_enabled=true
	e.fog_density=.009
	e.fog_light_color=e.background_color.lightened(.14)
	e.fog_light_energy=.63
	e.fog_sun_scatter=.08
	for sign_x in [-1,1]:
		for i in 18:
			var x=sign_x*(.52+i*1.08)
			for row in 3:
				part(Vector3(x,-.32-row*.46,9.46+row*.48),Vector3(1.05,.48,1.2),DARK)
		for i in 5:
			column(Vector3(15.*sign_x,0,-14.+i*4.5))
		for i in 9:
			part(Vector3(sign_x*10.28,-.24,-8.+2*i),Vector3(2.,.62,1.95),BASALT)
		for i in (58 if chapter in [1,3] else 0):
			var a=i*PI/58.
			var u=Vector3(sin(a)*sign_x,0,cos(a))
			part(u*4.1+Vector3.UP*.012,Vector3(.024,.018,.14 if i%2 else .32),SAND,0,Vector3(0,a*sign_x,0))
		for i in 14:
			var z=-6.2+i*.95
			part(Vector3(7.91*sign_x,.012,z),Vector3(.21,.017,.21),BRASS,4)
	part(Vector3(0,-.26,0),Vector3(23,.38,19),BASALT)
	for x in range(-7,8):
		for z in range(-6,7):
			var c=["444952","53565b","474d58","50535b","414957"][rng.randi_range(0,4)]
			part(Vector3(x*1.5,-.1,z*1.4),Vector3(1.481,.2,1.382),c)
	if chapter in [1,3]:lotus(Vector3(0,.013,0),3.15 if chapter==1 else 4.45,false)
	else:
		for x in [-4.,4.]:
			for z in [-4.,0.,4.]:
				lotus(Vector3(x,.012,z),1.22,false)
	for sign_x in [-1,1]:
		for z in [[-7.3,1.6],[-7.3,-2.6,2.35,7.2],[-6.9,-3.2,1.7,5.8],[-7.3,-1.2,6.5]][chapter]:
			column(Vector3((11.85 if sign_x>0 and z>-3. else 9.8)*sign_x,0,z))
		for z in [-4.9,4.65]:
			lamp(Vector3(8.45*sign_x,0,z))
		for x in [3.85,7.1]:
			column(Vector3(sign_x*x,0,-8))
		for z in [-6.66,6.66]:
			part(Vector3(0,.006,z+sign_x*.1),Vector3(17,.008,.038),BRASS)
		for i in (7 if sign_x<0 and chapter==3 else 0):
			part(Vector3(0,.1+i*.19,-7.2-i*.34),Vector3(6.3-i*.23,.21,.44),SLATE)
		lamp(Vector3(3.1*sign_x,0,-6.89))
		for i in 24:
			var x=rng.randf_range(-9.,9.)
			var w=rng.randf_range(.11,.45)
			part(Vector3(x,.035,sign_x*rng.randf_range(7.,8.4)),Vector3(w,w*.59,w*.72),DARK,5,Vector3(.2,x,.16))
		for i in (3 if chapter!=2 else 0):
			jar(Vector3(sign_x*[6.1,6.7,5.7][i],0,sign_x*[3.25,2.96,-4.25][i]))
		for i in 10:
			var p=Vector3(sign_x*rng.randf_range(3.,9.),rng.randf_range(.1,.6),rng.randf_range(-7.,7.))
			fog.append([veil(self,p,Vector2(6.,2.5),1),p])
	for y in 10:
		for x in range(-6,7):
			if chapter!=3 and abs(x*2+(y%2))<2.7 and y<6:continue
			part(Vector3(x*2+(y%2),y*.86+.43,-10),Vector3(1.98,.84,1.4),DARK)
	for i in (5 if chapter==3 else 0):
		part(Vector3(0,4.12,-9.21+i*.085),Vector3(6.52-i*.44,.18,6.52-i*.44),[BASALT,SAND,BRASS,DARK,SLATE][i],48,Vector3(PI/2,0,0))
	if chapter==3:lotus(Vector3(0,4.12,-8.76),2.04,true)
	dress()
	for x in [-7,-4,4,7]:
		part(Vector3(x,6.86,-8),Vector3(4.5,1.,1.84),BASALT)
	bake()
	var sparks=CPUParticles3D.new()
	sparks.amount=[48,154,61,120][chapter]
	sparks.lifetime=4.
	sparks.preprocess=4.
	sparks.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents=Vector3(10.,.2,8.)
	sparks.gravity=Vector3(.09,.32,0)
	sparks.direction=Vector3.UP
	sparks.initial_velocity_min=.16
	sparks.initial_velocity_max=.69
	var fleck=BoxMesh.new()
	fleck.size=Vector3(.022,.048,.022)
	var gold=StandardMaterial3D.new()
	gold.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color=Color("ffb351" if chapter%2 else "88dada")
	fleck.material=gold
	sparks.mesh=fleck
	sparks.cast_shadow=0
	add_child(sparks)

func _process(dt):
	clock+=dt
	for i in lamps.size():
		var f=sin(clock*9+i)*.14+cos(clock*14+i*2)*.095
		lamps[i][0].light_energy=1.88+f
		lamps[i][1].scale.y=1.+f*.6
	for i in fog.size():
		fog[i][0].position=fog[i][1]+Vector3.RIGHT*sin(clock*.24+i)*1.9

func dress():
	# The far bank is visible in reverse angles above the waterline.
	for i in range(-9,10):
		var far=Vector3(i*3.4,-.85,19.+cos(i*.91)*2.)
		var high=4.3+2.1*cos(i*.84)
		part(far+Vector3.UP*high*.5,Vector3(2.55,high,3.2),BASALT,8)
		for tier in 5:
			var span=3.12-.52*tier
			part(far+Vector3.UP*(high+tier*.56),Vector3(span,.57,span),DARK,8)
		part(far+Vector3.UP*(high+3.),Vector3(.2,1.7,.2),BRASS,6)
		if i%2==0:veil(self,far+Vector3(0,high-.4,-1.62),Vector2(.96,1.66),2)

	var lake=MeshInstance3D.new()
	lake.mesh=PlaneMesh.new()
	lake.scale=Vector3(33,1,32)
	lake.position.y=-.62
	var water=ShaderMaterial.new()
	water.shader=preload("water.gdshader")
	lake.material_override=water
	add_child(lake)
	for k in [-1,1]:
		# The gateway is framed by stone guardians at every threshold.
		for i in 8:
			var span=2.55-maxf(i-4,0.)*.22
			part(Vector3(k*span,.4+i*.78,-9.1),Vector3(.85,.75,1.3),SLATE,8)
			part(Vector3(k*span,.755+i*.78,-9.1),Vector3(1.02,.06,1.42),BRASS,8)
		if chapter in [0,3]:
			var statue=preload("res://assets/models/boss_vrikodara.glb").instantiate()
			add_child(statue)
			statue.position=Vector3(5.5*k,.8,-7.35)
			statue.scale=Vector3.ONE*(2.8 if chapter==3 else 2.)
			statue.rotation.y=-k*.48
			var player=statue.find_children("*","AnimationPlayer")[0]
			player.play("idle")
			player.seek(.56,true)
			player.pause()
			for body in statue.find_children("*","MeshInstance3D"):
				var bronze=StandardMaterial3D.new()
				bronze.albedo_color=Color("5d594f")
				bronze.metallic=.54
				bronze.roughness=.78
				body.material_override=bronze
			part(Vector3(5.5*k,.4,-7.35),Vector3(3.2,.8,2.9),BASALT,8)
		if chapter==0:
			for i in 5:
				part(Vector3(k*(9.1+i*.55),-.09*i,0),Vector3(.52,.21,15.),DARK)
			for z in [-5.,-2.,1.,4.]:
				part(Vector3(k*7.6,.22,z),Vector3(.31,.46,.31),BRASS,8)
				veil(self,Vector3(k*7.6,.55,z),Vector2(.46,.67),2)
		if chapter==1:
			for i in 7:
				var x=k*(3.4+i*.88)
				part(Vector3(x,3.1,-8.7),Vector3(.48,6.3,.62),BASALT)
				for j in 18:
					part(Vector3(x+.33,6.4-j*.28,-8.1),Vector3(.11,.31,.11),BRASS,6,Vector3(0,0,.43 if j%2 else -.43))
				veil(self,Vector3(x,1.45,-8.3),Vector2(1.65,4.4),2)
		if chapter==2:
			for i in 9:
				for j in 5:
					part(Vector3(k*8.9,j*.89+.44,-7.+i*1.79),Vector3(.88,.84,1.72),DARK)
					for l in 4:
						part(Vector3(k*8.43,j*.89+.33+l*.11,-7.+i*1.79),Vector3(.03,.035,.4+.21*((i+j+l)%5)),SAND)
		if chapter==3:
			for i in 16:
				part(Vector3(k*(2.3+i*.34),3.5+pow(i*.16-1.,2),-7.5),Vector3(.33,.38,.15),BRASS,6,Vector3(0,0,k*.5))
	if chapter!=3:
		part(Vector3(0,6.38,-9.15),Vector3(6,.66,1.7),DARK)
		part(Vector3(0,6.,-9.15),Vector3(6.4,.13,1.84),BRASS)
		for i in 16:
			part(Vector3(0,-.14,-9.6-i*.76),Vector3(4.5,.26,.73),SLATE)
		for x in [-1.75,1.75]:
			lamp(Vector3(x,0,-11.))
		for i in 3:
			part(Vector3(0,.015,-6.65-.42*i),Vector3(.45,.02,.45),BRASS,4)
	if chapter in [1,2]:
		for p in ([Vector3(-5,0,1),Vector3(5,0,-1),Vector3(0,0,-4.4)] if chapter==1 else [Vector3(-4,0,3.8),Vector3(4,0,.1),Vector3(-4,0,-4.)]):
			markers.append(p)
			part(p+Vector3.UP*.18,Vector3(1.45,.36,1.45),BASALT,8)
			part(p+Vector3.UP*.42,Vector3(1.22,.14,1.22),BRASS,8)
			part(p+Vector3.UP*.91,Vector3(.83,.96,.41),SAND if chapter==2 else DARK,8)
			for j in markers.size():part(p+Vector3(0,.74+j*.23,.21),Vector3(.56,.073,.08),BRASS)
			if chapter==2:
				for side in [-1,1]:
					for j in 8:
						var width=.24+.17*sin(j*4.+markers.size())
						part(p+Vector3(.04*side,.59+j*.087,side*.212),Vector3(width,.026,.022),BRASS)
					for j in 3:
						part(p+Vector3((j-1)*.18,1.32,side*.212),Vector3(.088,.088,.018),BRASS,0,Vector3(0,0,.785))
			var rune=OmniLight3D.new()
			rune.position=p+Vector3.UP*1.68
			rune.light_color=Color("fc7028" if chapter==1 else "5be0ec")
			rune.light_energy=2.
			rune.omni_range=3.5
			add_child(rune)
			runes.append(rune)

func resolve(a):
	for p in markers:
		var v=a.position-p
		if v.length()<1.04:a.position=p+(v.normalized() if v.length()>.001 else Vector3.RIGHT)*1.04
	for obj in urns:
		var v=a.position-obj.position
		if v.length()<.64:a.position=obj.position+v.normalized()*.64
	a.confine()

