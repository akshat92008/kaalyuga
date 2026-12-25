extends MeshInstance3D
var stamps=[]
const SUN=Color("ff7822")
const ICE=Color("5ceeff")
const RED=Color("f91842")

func _ready():
	mesh=ImmediateMesh.new()
	var m=ShaderMaterial.new()
	m.shader=preload("brush.gdshader")
	material_override=m
	cast_shadow=0

func mark(p,dir,kind,weight=1.):
	if stamps.size()>=12:stamps.pop_front()
	var life=.46 if kind in ["fire","wrath","pool","slam"] else .225
	stamps.append([p,dir.normalized(),kind,weight,0.,life])
	draw_all()

func advance(dt):
	if stamps.is_empty():return
	for i in range(stamps.size()-1,-1,-1):
		stamps[i][4]+=dt
		if stamps[i][4]>=stamps[i][5]:stamps.remove_at(i)
	draw_all()

func point(p,u,v,c):
	mesh.surface_set_color(c)
	mesh.surface_set_uv(Vector2(u,v))
	mesh.surface_add_vertex(p)

func strip(prev,flank,center,span,v,u,col):
	point(prev-flank,v,0.,col)
	point(prev+flank,v,1.,col)
	point(center+span,u,1.,col)
	point(prev-flank,v,0.,col)
	point(center+span,u,1.,col)
	point(center-span,u,0.,col)

func draw_all():
	mesh.clear_surfaces()
	if stamps.is_empty():return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in stamps:
		var p=a[0]
		var dir=a[1]
		var kind=a[2]
		var f=a[4]/a[5]
		var scale_factor=a[3]
		var spiral=kind in ["fire","wrath","pool","slam"]
		var guard=kind=="guard"
		if kind in ["iron","flesh","guard","fire"]:crescent(p,dir,f,scale_factor,guard,kind=="fire")
		var col=RED if kind in ["wrath","pool","slam"] else ICE if guard else SUN
		col.a=1.-smoothstep(.46,1.,f)
		var n=(7 if kind=="fire" else 9) if spiral else (8 if guard else 6)
		for i in n:
			var angle=i*TAU/n
			var ray=dir.rotated(Vector3.UP,angle)
			var prev=Vector3.ZERO
			var flank=Vector3.ZERO
			var steps=20 if spiral or guard else 4
			for j in steps+1:
				var u=float(j)/steps
				var center:Vector3
				var span:Vector3
				var width=(.012+sin(pow(u,.74)*PI))*(1.-f*.89)*scale_factor
				if spiral:
					var turn=ray.rotated(Vector3.UP,(u*(.64+.46*sin(i*1.4))+f*.77)*(-1 if kind=="wrath" else 1))
					var radius=(.14+u*.82+f*.38)*scale_factor*(1.+.12*sin(i*43.))
					if kind=="pool":radius=.64*(1.-f*.7)
					var height=.05+.15*sin(u*PI)
					if kind!="slam":height+=pow(u,3.)*(.98+.67*sin(i*8.)+f*.55)
					if kind in ["pool","wrath"]:height+=u*(1.5+f)
					center=p+turn*radius+Vector3.UP*height
					span=(turn*.38+Vector3.UP*.73)*width*.26
					if kind=="slam":span=turn*width*.072
				else:
					var right=Vector3(.94,0,-.342)
					var up=Vector3(-.22,.77,-.61)
					var tangent=right*cos(angle+.48)+up*sin(angle+.48)
					var len=(1.32 if i%2==0 else .63)*scale_factor*(.83+.22*sin(i*4.))
					var jag=.087*sin(j*7.8+i*43.) if guard and j>0 else 0.
					center=p+tangent*(u*.87+f*.54)*len+dir*(.33*u+.11)+up*jag
					span=(right*sin(angle+.48)-up*cos(angle+.48))*width*(.063 if guard else .11)
				if j>0:strip(prev,flank,center,span,float(j-1)/steps,u,col)
				prev=center
				flank=span
	mesh.surface_end()

func crescent(p,dir,f,power,guard,fire):
	var lateral=dir.cross(Vector3.UP).normalized()
	var incline=.65 if guard else -.49
	var count=4 if fire else 3
	for i in count:
		var tint=ICE if guard else SUN
		if i==1:tint=Color("edffff" if guard else "fff3a3")
		if i==2:tint=Color("266cff" if guard else "ff3122")
		tint.a=1.-smoothstep(.38,1.,f)
		var prev=Vector3.ZERO
		var edge=Vector3.ZERO
		for j in 29:
			var u=j/28.
			var t=lerpf(-1.67+f*1.21,1.35+f*.47,u)+.085*i
			var radius=power*(1.09+.10*i+.48*f)
			var ray=lateral*sin(t)+dir*cos(t)
			var h=sin(t)*incline+.035*i
			if fire:
				ray=ray.rotated(Vector3.UP,i*1.62)
				h=.27+.6*u+.11*sin(11.*u+f*7.)
				radius*=.67
			var c=p+ray*radius+Vector3.UP*h
			if not fire:c-=dir*power*.92
			var width=power*(.145 if i==0 else .024)*(1.-.76*f)*pow(maxf(0.,sin(u*PI)),.77)
			var delta=(ray+Vector3.UP*.68)*width
			if j>0:strip(prev,edge,c,delta,(j-1)/28.,u,tint)
			prev=c
			edge=delta
