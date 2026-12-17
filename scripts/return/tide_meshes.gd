extends RefCounted
## Only immutable geometry is shared. Keep this cache independent of the
## creature and prism scripts, which also load their own shaders.
const SCUTE_COUNT := 5
static var _scutes: Dictionary[int, ArrayMesh] = {}
static var _lotus: Array[ArrayMesh] = []


static func lotus(build: Callable) -> Array[ArrayMesh]:
	if _lotus.is_empty():
		_lotus = build.call()
	return _lotus


# Round the central ridge and fold each scalloped edge down over the next.
static func scute(index: int) -> ArrayMesh:
	const WIDTH := 25
	if _scutes.has(index):
		return _scutes[index]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 9:
		var v := row/8.0
		for col in WIDTH:
			var u := col/12.0 - 1.0
			var phi := u*(1.46 + 0.148*v + 0.095*sin(index*2.7)) + 0.023*sin(v*PI + index)
			var theta := (index-2)*0.508 + (v-0.5)*0.65 - 0.289*absf(u)
			var lobe := cos(9.0*u + 0.15*index)
			theta += 0.047*lobe + 0.109*absf(u)*sin(1.7*index)
			var bevel := smoothstep(0.0, 0.48, v)*(1.0-smoothstep(0.84, 1.0, v))
			var size := 0.646 + 0.09*bevel + 0.013*sin(PI*v)
			size += 0.021*lobe + 0.072*smoothstep(0.58, 0.97, absf(u))*bevel
			var point := Vector3(sin(phi)*cos(theta)*1.047, cos(phi)*cos(theta)*0.91, sin(theta)*1.06)
			st.set_uv(Vector2(u, v))
			st.set_uv2(Vector2(index, 0))
			st.add_vertex(point*size)
			if row and col:
				var k := row*WIDTH+col
				for n: int in [k-WIDTH-1, k-WIDTH, k-1, k-1, k-WIDTH, k]:
					st.add_index(n)
	st.generate_normals()
	_scutes[index] = st.commit()
	return _scutes[index]
