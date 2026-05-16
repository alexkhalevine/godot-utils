@tool
extends MultiMeshInstance3D

@export var instance_count: int = 2000:
	set(v):
		instance_count = v
		_refresh()

@export var area_size: Vector2 = Vector2(400, 400):
	set(v):
		area_size = v
		_refresh()

@export var random_seed: int = 42:
	set(v):
		random_seed = v
		_refresh()

@export var repopulate: bool = false:
	set(v):
		if v:
			_populate()
			repopulate = false

@export var shader: Shader = preload("res://assets/shaders/grass3dshader.gdshader"):
	set(v):
		shader = v
		_refresh()


func _ready() -> void:
	_populate()


func _refresh() -> void:
	if is_inside_tree():
		_populate()


const BLADE_SIZE_SMALL: float = 4.0  # min blade height in world units (~30cm)
const BLADE_SIZE_LARGE: float = 10.0  # max blade height (~75cm) — visible from top-down camera


func _populate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed

	var blade := PlaneMesh.new()
	blade.size = Vector2(0.15, 1.0)
	blade.orientation = PlaneMesh.FACE_Z
	blade.subdivide_depth = 4

	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("size_small", BLADE_SIZE_SMALL)
	mat.set_shader_parameter("size_large", BLADE_SIZE_LARGE)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	mm.instance_count = instance_count

	var lift: float = BLADE_SIZE_LARGE * 0.5
	var hx: float = area_size.x * 0.5
	var hz: float = area_size.y * 0.5
	for i in instance_count:
		# Local-space position — the node's transform translates instances to world
		var x := rng.randf_range(-hx, hx)
		var z := rng.randf_range(-hz, hz)
		var angle := rng.randf() * TAU
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, angle), Vector3(x, lift, z)))

	# Custom AABB in local space so frustum culling AND the editor selection box are correct
	var aabb_pos := Vector3(-hx, 0.0, -hz)
	var aabb_size := Vector3(area_size.x, BLADE_SIZE_LARGE * 2.0, area_size.y)
	mm.custom_aabb = AABB(aabb_pos, aabb_size)

	multimesh = mm
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(aabb_pos, aabb_size)
	print("[GrassPatch] populated %d instances, area %s" % [instance_count, area_size])
