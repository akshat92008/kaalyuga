extends RefCounted
# Smooth across texture seams without welding vertices or altering weights.
static var cache={}
static func polish(source):
	if cache.has(source):return cache[source]
	if source.get_surface_count()!=1 or source.get_blend_shape_count()!=0:return source
	var a=source.surface_get_arrays(0)
	var v=a[Mesh.ARRAY_VERTEX]
	var n=a[Mesh.ARRAY_NORMAL]
	var idx=a[Mesh.ARRAY_INDEX]
	if not idx or not n:return source
	var sums={}
	for i in range(0,idx.size(),3):
		var p=v[idx[i]]
		var q=v[idx[i+1]]
		var r=v[idx[i+2]]
		var normal=(r-p).cross(q-p)
		sums[p]=sums.get(p,Vector3.ZERO)+normal
		sums[q]=sums.get(q,Vector3.ZERO)+normal
		sums[r]=sums.get(r,Vector3.ZERO)+normal
	for i in v.size():
		var normal=sums.get(v[i],n[i]).normalized()
		var weight=smoothstep(.53,.87,normal.dot(n[i]))
		n[i]=n[i].lerp(normal,.78*weight).normalized()
	a[Mesh.ARRAY_NORMAL]=n
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},source.surface_get_format(0)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	result.surface_set_material(0,source.surface_get_material(0))
	cache[source]=result
	return result
