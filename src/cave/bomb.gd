class_name Bomb
extends Node3D
## Pétard gobelin : rebondit, puis ouvre un trou dans la grotte.

var _v := Vector3.ZERO
var _t := 1.7
var _cave: CaveWorld
## Seul le lanceur creuse et blesse les monstres ; chez les autres, le pétard est un décor (mais le souffle fait mal).
var mine := true


func throw(pos: Vector3, vel: Vector3, cave: CaveWorld) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_position = pos
	_v = vel
	_cave = cave
	Assets.node("gobelin", "bombe", self).scale = Vector3.ONE * 1.6
	Flicker.make(self, Vector3(0, 0.2, 0), Color(1, 0.6, 0.2), 1.2, 3.0)


func _process(delta: float) -> void:
	_t -= delta
	_v.y -= 14.0 * delta
	rotate_x(delta * _v.length())
	var next := global_position + _v * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, next + _v.normalized() * 0.1, 1))
	if hit:
		_v = _v.bounce(hit.normal) * 0.42
		next = hit.position + hit.normal * 0.11
	global_position = next
	if _t <= 0.0:
		if mine:
			Net.tell("boum", [global_position])
			boom(global_position)
		elif _t < -0.6:
			boom(global_position)


func boom(p: Vector3) -> void:
	Fx.burst("explosion", p, Vector3.UP, Color(1.0, 0.55, 0.2))
	Fx.burst("roche", p, Vector3.UP, Color(0.5, 0.45, 0.4))
	Fx.burst("poussiere", p, Vector3.UP, Color(0.5, 0.45, 0.4))
	Sfx.at("explosion", p, 6.0)
	Events.noise_made.emit(p, 25.0)
	if mine:
		_break(p)
	var pl: Player = get_tree().get_first_node_in_group("joueur")
	if pl:
		var d := pl.global_position.distance_to(p)
		Events.shake.emit(clampf(1.2 - d / 10.0, 0.0, 1.0))
		if d < 3.2:
			pl.hurt(35.0 * (1.1 - d / 3.2), p)
	queue_free()


func _break(p: Vector3) -> void:
	if _cave:
		PlaceState.dig(Net.place(), p, 2.3)
	for m in get_tree().get_nodes_in_group("monstre_actif"):
		var d: float = m.center().distance_to(p)
		if d < 4.0:
			m.hurt(int(60 * (1.2 - d / 4.0)), p, 11.0, true)
	for o in get_tree().get_nodes_in_group("filon"):
		if o.global_position.distance_to(p) < 2.6 and Game.stat("pioche") >= Db.METALS[o.metal].tier:
			o.blast()
