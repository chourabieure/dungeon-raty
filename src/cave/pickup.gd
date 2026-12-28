class_name Pickup
extends Node3D
## Butin : jaillit, retombe, puis file vers le joueur. Trajectoire simulée à la main (pas de RigidBody).

const COLORS := {"viande_rat": Color(0.8, 0.35, 0.3), "aile_chauve": Color(0.45, 0.25, 0.4), "gelee": Color(0.4, 0.9, 0.5), "champignon": Color(0.3, 0.85, 0.75), "os": Color(0.9, 0.85, 0.7), "chair_zombie": Color(0.5, 0.6, 0.4)}

var id := ""
var _v := Vector3.ZERO
var _t := 0.0
var _rest := false
var _refused := 0.0


static func drop(parent: Node, what: String, pos: Vector3, dir: Vector3) -> void:
	var p := Pickup.new()
	p.id = what
	parent.add_child(p)
	p.global_position = pos
	p._v = dir * randf_range(1.5, 3.0) + Vector3(randf_range(-1.5, 1.5), randf_range(1.5, 3.2), randf_range(-1.5, 1.5))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m: MeshInstance3D
	if id == "or":
		m = Assets.node("grotte", "pepite", self)
		Assets.tint(m, Color(1.0, 0.75, 0.2))
		m.scale = Vector3.ONE * 0.6
	elif Db.METALS.has(id):
		m = Assets.node("grotte", "pepite", self)
		Assets.tint(m, Db.METALS[id].color)
	elif id == "os":
		m = Assets.node("grotte", "os", self)
		m.scale = Vector3.ONE * 0.6
	else:
		m = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.09
		s.height = 0.15
		s.radial_segments = 10
		s.rings = 5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = COLORS.get(id, Color.WHITE)
		mat.roughness = 0.5
		mat.emission_enabled = true
		mat.emission = mat.albedo_color * 0.25
		s.material = mat
		m.mesh = s
		add_child(m)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_t += delta
	_refused -= delta
	rotation.y += delta * 3.0
	var pl: Player = get_tree().get_first_node_in_group("joueur")
	if pl == null or pl.dead:
		return
	var to := pl.global_position + Vector3.UP * 0.6 - global_position
	if _t > 0.45 and to.length() < 3.2 and _refused <= 0.0:
		_rest = false
		_v = _v.lerp(to.normalized() * (5.0 + _t * 6.0), 1.0 - exp(-10.0 * delta))
		global_position += _v * delta
		if to.length() < 0.45:
			_collect()
		return
	if _rest:
		return
	_v.y -= 12.0 * delta
	var next := global_position + _v * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, next + _v.normalized() * 0.08, 1))
	if hit:
		_v = _v.bounce(hit.normal) * 0.35
		next = hit.position + hit.normal * 0.09
		if _v.length() < 0.7 and hit.normal.y > 0.5:
			_rest = true
	global_position = next
	if _t > 90.0:
		queue_free()


func _collect() -> void:
	if id == "or":
		Game.add_money(1)
		Sfx.ui("piece", -12.0)
	elif Game.bag_add(id):
		Events.toast.emit("+1 %s" % Db.item_name(id), Db.METALS[id].color.lerp(Color.WHITE, 0.3) if Db.METALS.has(id) else Color(0.9, 0.85, 0.7))
		Sfx.ui("ramasse", -9.0)
	else:
		Events.toast.emit("Sac plein !", Color(1, 0.55, 0.45))
		_refused = 3.0
		_v = Vector3(randf() - 0.5, 1.5, randf() - 0.5)
		return
	queue_free()
