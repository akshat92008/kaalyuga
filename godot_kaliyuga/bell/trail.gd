extends MeshInstance3D
var line=[]
var mat=ShaderMaterial.new()
func _ready():
	mesh=ImmediateMesh.new()
	mat.shader=preload("fire.gdshader")
	material_override=mat
	cast_shadow=0

func clear():
	line.clear()
	mesh.clear_surfaces()

func sweep(a,b,hot):
	line.append([a,b])
	if line.size()>14:line.pop_front()
	mesh.clear_surfaces()
	if line.size()<2:return
	mat.set_shader_parameter("fade",1.)
	mat.set_shader_parameter("heat",hot)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in line.size()-1:
		var prev=line[maxi(i-1,0)]
		var next=line[mini(i+2,line.size()-1)]
		for j in (4 if i==line.size()-2 else 3):
			var u=j/3.
			for k in 2:
				mesh.surface_set_uv(Vector2((i+u)/(line.size()-1.),k))
				mesh.surface_add_vertex(line[i][k].cubic_interpolate(line[i+1][k],prev[k],next[k],u))
	mesh.surface_end()
