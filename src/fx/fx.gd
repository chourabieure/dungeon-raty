class_name Fx
extends Node3D
## Particules GPU en réserve fixe : aucune allocation en jeu. Un seul Fx actif par scène.

const POOL := 5
## amount, durée, vitesse, gravité, taille, étalement, émissif
const KINDS := {
	"roche": [22, 0.9, 4.0, 11.0, 0.055, 55.0, 0.0],
	"etincelle": [18, 0.45, 6.5, 9.0, 0.022, 50.0, 5.0],
	"poussiere": [14, 1.3, 0.9, -0.15, 0.32, 85.0, 0.0],
	"glu": [18, 0.7, 3.4, 10.0, 0.06, 70.0, 0.0],
	"eclat": [30, 0.8, 4.5, 7.0, 0.04, 80.0, 3.0],
	"explosion": [60, 0.9, 7.0, 3.0, 0.20, 180.0, 4.0],
	"vapeur": [40, 1.6, 1.8, -1.2, 0.30, 35.0, 0.0],
}

static var current: Fx
static var _meshes := {}

var _pools := {}
var _next := {}


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	for k: String in KINDS:
		_pools[k] = []
		_next[k] = 0
		for i in POOL:
			var p := _make(k)
			add_child(p)
			_pools[k].append(p)


func _make(kind: String) -> GPUParticles3D:
	var d: Array = KINDS[kind]
	var soft := kind in ["poussiere", "vapeur", "explosion"]
	var p := GPUParticles3D.new()
	p.amount = d[0]
	p.lifetime = d[1]
	p.one_shot = true
	p.explosiveness = 0.6 if kind == "vapeur" else 0.96
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -5, Vector3.ONE * 10)
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = d[5]
	m.initial_velocity_min = d[2] * 0.35
	m.initial_velocity_max = d[2]
	m.gravity = Vector3(0, -d[3], 0)
	m.damping_min = 0.6
	m.damping_max = 2.4
	m.scale_min = 0.35
	m.scale_max = 1.3
	m.angle_min = -180
	m.angle_max = 180
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.12
	var ramp := Curve.new()
	if soft:
		ramp.add_point(Vector2(0, 0.35))
		ramp.add_point(Vector2(0.3, 1.0))
		ramp.add_point(Vector2(1, 1.2))
	else:
		ramp.add_point(Vector2(0, 1))
		ramp.add_point(Vector2(0.6, 0.8))
		ramp.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = ramp
	m.scale_curve = ct
	if soft:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.55))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		m.color_ramp = gt
	p.process_material = m
	p.draw_pass_1 = _mesh(kind, soft)
	return p


## Un maillage et un matériau par effet, partagés par toute la réserve et gardés d'une descente à l'autre.
static func _mesh(kind: String, soft: bool) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var d: Array = KINDS[kind]
	var out: Mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	if soft:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * d[4]
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_texture = _blob()
		mat.proximity_fade_enabled = true
		mat.proximity_fade_distance = 0.3
		q.material = mat
		out = q
	else:
		var b := BoxMesh.new()
		b.size = Vector3(1, 0.7, 0.8) * d[4]
		b.material = mat
		out = b
	if d[6] > 0.0:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(d[6], d[6], d[6])
	_meshes[kind] = out
	return out


static var _blob_tex: GradientTexture2D


static func _blob() -> Texture2D:
	if _blob_tex == null:
		_blob_tex = GradientTexture2D.new()
		_blob_tex.fill = GradientTexture2D.FILL_RADIAL
		_blob_tex.fill_from = Vector2(0.5, 0.5)
		_blob_tex.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.8))
		g.set_color(1, Color(1, 1, 1, 0))
		_blob_tex.gradient = g
		_blob_tex.width = 64
		_blob_tex.height = 64
	return _blob_tex


static func burst(kind: String, pos: Vector3, normal: Vector3, color: Color) -> void:
	if current == null or not current.is_inside_tree():
		return
	var pool: Array = current._pools[kind]
	var p: GPUParticles3D = pool[current._next[kind]]
	current._next[kind] = (current._next[kind] + 1) % POOL
	var up := normal if normal.length() > 0.1 else Vector3.UP
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	p.global_transform = Transform3D(Basis(side, up, side.cross(up)), pos + up * 0.04)
	(p.process_material as ParticleProcessMaterial).color = color
	p.reset_physics_interpolation()
	p.restart()
