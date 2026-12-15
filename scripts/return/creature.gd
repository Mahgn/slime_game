extends Node3D
## A visual rig only. The caller advances every motion with its own clock.

const PAINT := preload("res://shaders/return/spirit.gdshader")
const SIDES := [-1.0, 1.0]
const UP := Vector3.UP

var _body: Node3D
var _face: Node3D
var _sphere: SphereMesh
var _materials: Array[ShaderMaterial] = []
var _time := 0.0
var _stride := 0.0
var _last_hit := 0.0
var _turn := 0.0


func _advance(delta: float, speed: float, hurt: float) -> void:
	_time += delta
	_stride += delta * (5.0 + speed * 10.0)
	if hurt != _last_hit:
		for mat in _materials:
			mat.set_shader_parameter("flash", hurt*hurt)
		_last_hit = hurt


func _pigment(low: Color, mid: Color, high: Color, shine := 0.3,
		shader: Shader = PAINT) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("shade", Vector3(low.r, low.g, low.b))
	mat.set_shader_parameter("paint", Vector3(mid.r, mid.g, mid.b))
	mat.set_shader_parameter("light", Vector3(high.r, high.g, high.b))
	if shader == PAINT:
		mat.set_shader_parameter("glaze", shine)
	_materials.append(mat)
	return mat


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = at
	return pivot


func _shape(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	node.scale = size
	return node


func _oval(parent: Node3D, at: Vector3, radii: Vector3, mat: Material) -> MeshInstance3D:
	return _shape(parent, _sphere, at, radii, mat)


func _stroke(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var rod := _oval(parent, (a + b) * 0.5, Vector3(radius, a.distance_to(b) * 0.62, radius), mat)
	rod.quaternion = Quaternion(UP, a.direction_to(b))
	return rod


func _setup() -> void:
	_body = _joint(self, Vector3.ZERO)
	_sphere = SphereMesh.new()
	_sphere.radius = 1.0
	_sphere.height = 2.0
	_sphere.radial_segments = 24
	_sphere.rings = 14
