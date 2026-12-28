class_name Ore
extends StaticBody3D
## Filon. Un point faible scintille et se déplace à chaque coup : le viser casse le filon plus vite et donne un bonus.

var metal := "bronze"
## Lieu et clé communs à tous les joueurs : les points de vie sont tenus par l'hôte (PlaceState).
var place := ""
var key := ""
var hp := 3.0
var _nuggets: MeshInstance3D
var _weak: Node3D
var _weak_pos := Vector3.ZERO
var _base: Node3D
var _shake := 0.0
var _streak := 0
var _local := false


func setup(m: String, pos: Vector3, normal: Vector3) -> void:
	metal = m
	hp = PlaceState.left(place, key, Db.METALS[m].hp)
	position = pos - normal * 0.05
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
	basis = Basis(side, normal, side.cross(normal)).rotated(normal, float(hash(pos) % 628) * 0.01)
	collision_layer = 16
	collision_mask = 0
	_base = Node3D.new()
	add_child(_base)
	Assets.node("grotte", "filon", _base)
	_nuggets = Assets.node("grotte", "pepites", _base)
	Assets.tint(_nuggets, Db.METALS[m].color)
	_nuggets.set_instance_shader_parameter("sheen", 0.16 + 0.05 * Db.METALS[m].tier)
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.42
	col.shape = s
	col.position.y = 0.04
	add_child(col)
	_weak = Node3D.new()
	_base.add_child(_weak)
	var spr := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.16
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = Fx._blob()
	mat.albedo_color = Db.METALS[m].color.lerp(Color.WHITE, 0.4) * 2.2
	q.material = mat
	spr.mesh = q
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.visibility_range_end = 9.0
	_weak.add_child(spr)
	_move_weak()
	if Db.METALS[m].tier >= 4:
		var l := OmniLight3D.new()
		l.light_color = Db.METALS[m].color
		l.light_energy = 0.7
		l.omni_range = 3.5
		l.position.y = 0.5
		add_child(l)
		LightBudget.register(l, false)


## Niveau de pioche nécessaire.
func needs() -> int:
	return Db.METALS[metal].tier


func _move_weak() -> void:
	var a := randf() * TAU
	var r := randf_range(0.08, 0.24)
	_weak_pos = Vector3(cos(a) * r, 0.36 - r * 0.45, sin(a) * r)
	_weak.position = _weak_pos


func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 5.0)
		_base.position = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.05 * _shake
		_nuggets.set_instance_shader_parameter("flash", _shake * 0.35)
	else:
		set_process(false)


## Renvoie true si le point faible a été touché.
func mine(at: Vector3, dir: Vector3) -> bool:
	var tier: int = Db.METALS[metal].tier
	var pick := int(Game.stat("pioche"))
	set_process(true)
	if pick < tier:
		Fx.burst("etincelle", at, -dir, Color(1, 0.7, 0.3))
		Sfx.at("tinte", at, 0.0, 0.7)
		Events.toast.emit("%s : il faut une pioche niveau %d" % [Db.METALS[metal].name, tier], Color(1, 0.6, 0.45))
		_shake = 0.3
		return false
	# Distance entre l'axe de visée et le point faible.
	var w := _weak.global_position
	var crit := (w - at).cross(dir).length() < 0.13
	_streak = _streak + 1 if crit else 0
	_shake = 1.0
	Fx.burst("roche", at, -dir, Color(0.5, 0.48, 0.46))
	Fx.burst("eclat" if crit else "etincelle", at, -dir, Db.METALS[metal].color.lerp(Color.WHITE, 0.3))
	Sfx.at("minerai", at, 1.0 if crit else -3.0, 1.0 + 0.07 * _streak)
	_strike((1.0 + 0.45 * (pick - tier)) * (2.0 if crit else 1.0), crit)
	return crit


## Pulvérisé d'un coup (pétard).
func blast() -> void:
	_strike(999.0, false)


func _strike(dmg: float, crit: bool) -> void:
	var loot := []
	for i in 2 + (1 if crit else 0) + (1 if randf() < 0.25 else 0):
		loot.append(PlaceState.loot_at(metal, global_position + global_basis.y * 0.3, global_basis.y))
	_local = true
	PlaceState.strike(place, key, Db.METALS[metal].hp, dmg, loot)


## L'hôte a compté un coup, le nôtre ou celui d'un autre.
func sync(left: float) -> void:
	hp = left
	if left <= 0.0:
		_break()
		return
	if not _local:
		_shake = 1.0
		set_process(true)
		Fx.burst("etincelle", global_position + global_basis.y * 0.3, global_basis.y, Db.METALS[metal].color)
		Sfx.at("minerai", global_position, -5.0)
	_local = false
	_move_weak()


func _break() -> void:
	Fx.burst("eclat", global_position, global_basis.y, Db.METALS[metal].color)
	Fx.burst("poussiere", global_position, global_basis.y, Color(0.55, 0.52, 0.5))
	Sfx.at("filon_casse", global_position, 1.0)
	if _local:
		Events.shake.emit(0.25)
	queue_free()
