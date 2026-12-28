class_name Mob
extends CharacterBody3D
## Monstre générique piloté par les données de Db.MOBS. Trois comportements : ground, flyer, hopper.
## Navigation : champ de flux partagé (FlowField). Endormi hors de portée => coût nul.
## Pour un monstre spécial, hériter et redéfinir `_think`, puis renseigner "script" dans Db.MOBS.

enum State { IDLE, CHASE, WINDUP, STRIKE, RECOVER, HURT, STAGGER, DEAD }

const WAKE := 24.0
const SIGHT := 11.0

var id := "rat"
var data: Dictionary
var hp := 10.0
var state := State.IDLE
var cave: CaveWorld
var rig: MobRig
var t := 0.0
var yaw := 0.0
var depth := 0
## Vrai si ce monstre est simulé ici ; sinon on affiche ce qu'envoie son gardien (voir MobSync).
var mine := true
## Numéro commun à tous les joueurs, ou -1.
var net_id := -1
var sync: MobSync

var _player: Player
var _knock := Vector3.ZERO
var _home := Vector3.ZERO
var _wander := Vector3.ZERO
var _orbit := randf() * TAU
var _cry := randf_range(2.0, 6.0)
var _cooldown := 0.0
var _stuck := 0.0
var _net_pos := Vector3.ZERO
var _net_vel := Vector3.ZERO
var _net_yaw := 0.0
var _net_age := 9.0
var _doomed := false


static func create(mob_id: String, stratum: int, world: CaveWorld) -> Mob:
	var d: Dictionary = Db.MOBS[mob_id]
	var m: Mob = (load(d.script) as GDScript).new() if d.has("script") else Mob.new()
	m.id = mob_id
	m.data = d
	m.depth = stratum
	m.cave = world
	m.hp = d.hp * Db.DEPTH_HP[stratum]
	return m


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(60)
	floor_snap_length = 0.3
	var col := CollisionShape3D.new()
	if data.height > data.radius * 2.2:
		var c := CapsuleShape3D.new()
		c.radius = data.radius
		c.height = data.height
		col.shape = c
		col.position.y = data.height * 0.5
	else:
		var s := SphereShape3D.new()
		s.radius = data.radius
		col.shape = s
		col.position.y = data.radius if data.ai != "flyer" else 0.0
	add_child(col)
	rig = MobRig.new()
	rig.mob = self
	add_child(rig)
	_home = global_position
	yaw = randf() * TAU
	add_to_group("monstre")
	Events.noise_made.connect(_heard)
	sleep()


func sleep() -> void:
	set_physics_process(false)
	rig.set_process(false)
	rig.visible = false
	remove_from_group("monstre_actif")


func wake() -> void:
	set_physics_process(true)
	rig.set_process(true)
	rig.visible = true
	reset_physics_interpolation()
	add_to_group("monstre_actif")


## Un autre joueur simule ce monstre : on suit.
func follow() -> void:
	mine = false
	_net_pos = global_position
	_net_vel = Vector3.ZERO
	_net_yaw = yaw
	_net_age = 0.0
	if not is_physics_processing():
		wake()


func take_over() -> void:
	if mine:
		return
	mine = true
	_doomed = false
	_cooldown = 0.5
	if state != State.IDLE and state != State.DEAD:
		_go(State.CHASE)


func receive(pos: Vector3, vel: Vector3, y: float, s: int, time: float, life: float) -> void:
	if mine or state == State.DEAD:
		return
	_net_pos = pos
	_net_vel = vel
	_net_yaw = y
	_net_age = 0.0
	hp = life
	if s != state:
		if state == State.IDLE:
			Sfx.at("cri_" + id, center(), -3.0)
		if s == State.CHASE and state == State.IDLE or s == State.WINDUP:
			rig.pop()
		state = s as State
	t = time


func _follow(delta: float) -> void:
	t += delta
	_net_age += delta
	var goal := _net_pos + _net_vel * minf(_net_age, 0.2)
	if global_position.distance_to(goal) > 4.0:
		global_position = goal
		reset_physics_interpolation()
	else:
		global_position = global_position.lerp(goal, 1.0 - exp(-16.0 * delta))
	velocity = _net_vel if _net_age < 0.5 else Vector3.ZERO
	yaw = lerp_angle(yaw, _net_yaw, 1.0 - exp(-14.0 * delta))


func center() -> Vector3:
	return global_position + Vector3.UP * (data.height * 0.55 if data.ai != "flyer" else 0.0)


func vulnerable() -> bool:
	return state == State.STAGGER


func _heard(pos: Vector3, radius: float) -> void:
	if state == State.IDLE and is_physics_processing() and pos.distance_to(global_position) < radius:
		_alert()


func _alert() -> void:
	if state != State.IDLE or not mine:
		return
	_go(State.CHASE)
	rig.pop()
	Sfx.at("cri_" + id, center(), -3.0)
	# Réveille ses voisins proches, un par un.
	for m in get_tree().get_nodes_in_group("monstre_actif"):
		if m != self and m.state == State.IDLE and m.global_position.distance_to(global_position) < 5.0:
			get_tree().create_timer(randf_range(0.2, 0.6)).timeout.connect(m._alert)


func _go(s: State) -> void:
	state = s
	t = 0.0


func _physics_process(delta: float) -> void:
	if not mine:
		_follow(delta)
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("joueur")
		if _player == null:
			return
	if not cave.is_loaded(global_position):
		return
	t += delta
	_cooldown -= delta
	_cry -= delta
	var to := _player.global_position + Vector3.UP * 0.6 - center()
	var dist := to.length()
	if _cry <= 0.0 and dist < 14.0:
		_cry = randf_range(3.0, 8.0)
		Sfx.at("cri_" + id, center(), -14.0, 0.9)
	_think(delta, to, dist)
	_knock = _knock.move_toward(Vector3.ZERO, 22.0 * delta)
	if data.ai != "flyer" and not is_on_floor():
		velocity.y -= 16.0 * delta
	velocity += _knock * delta * 14.0
	move_and_slide()


func _think(delta: float, to: Vector3, dist: float) -> void:
	match state:
		State.IDLE:
			_idle(delta)
			if dist < SIGHT and not _player.dead and _sees(to):
				_alert()
		State.CHASE:
			if _player.dead or dist > WAKE:
				_go(State.IDLE)
				return
			_chase(delta, to, dist)
			if dist < data.reach + 0.35 and _cooldown <= 0.0 and _can_strike():
				_go(State.WINDUP)
				rig.pop()
		State.WINDUP:
			_turn(to, delta * 0.8)
			_steer(Vector3.ZERO, delta)
			if t >= data.windup:
				_go(State.STRIKE)
				var d := to.normalized()
				if data.ai == "flyer":
					velocity = d * 8.5
				else:
					velocity = Vector3(d.x, 0, d.z) * (5.5 if data.height < 1.0 else 3.4) + Vector3.UP * (2.4 if data.height < 1.0 else 0.0)
				Sfx.at("souffle", center(), -10.0, 0.8 if data.height > 1.0 else 1.4)
		State.STRIKE:
			if t < 0.22 and dist < data.reach + 0.15:
				_player.hurt(data.dmg * Db.DEPTH_DMG[depth], center(), self)
				if state == State.STRIKE:
					_go(State.RECOVER)
			elif t >= 0.26:
				_go(State.RECOVER)
		State.RECOVER:
			_steer(Vector3.ZERO if data.ai != "flyer" else Vector3.UP * 1.8 - to.normalized() * 2.5, delta)
			if t > 0.5:
				_cooldown = randf_range(0.35, 0.9)
				_go(State.CHASE)
		State.HURT:
			_steer(Vector3.ZERO, delta)
			if t > 0.22:
				_go(State.CHASE)
		State.STAGGER:
			_steer(Vector3.ZERO, delta)
			if t > 1.5:
				_go(State.CHASE)


func _can_strike() -> bool:
	# Deux attaquants à la fois au plus : lisible, jamais injuste.
	var n := 0
	for m in get_tree().get_nodes_in_group("monstre_actif"):
		if m.mine and (m.state == State.WINDUP or m.state == State.STRIKE):
			n += 1
	return n < 2


func _sees(to: Vector3) -> bool:
	if Engine.get_physics_frames() % 12 != get_instance_id() % 12:
		return false
	var c := center()
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + to, 1)).is_empty()


func _idle(delta: float) -> void:
	if t > 2.5:
		t = randf() * 1.5
		_wander = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) if randf() < 0.6 else Vector3.ZERO
		if global_position.distance_to(_home) > 3.5:
			_wander = (_home - global_position).normalized()
	var v: Vector3 = _wander * data.speed * 0.25
	if data.ai == "flyer":
		v.y = sin(Time.get_ticks_msec() * 0.002 + _orbit) * 0.4 + clampf((_home.y + 1.4 - global_position.y), -1.0, 1.0)
	_steer(v, delta)
	if _wander.length() > 0.1:
		_turn(_wander, delta)


func _chase(delta: float, to: Vector3, dist: float) -> void:
	var dir := to.normalized()
	var clear := dist < 3.0
	if not clear:
		var f := cave.flow.direction(center())
		if f != Vector3.ZERO:
			dir = f.lerp(dir, 0.25).normalized()
	if data.ai == "flyer":
		_orbit += delta * 2.2
		var goal: Vector3 = dir * data.speed
		if _cooldown > 0.0 and dist < 4.5:
			goal = to.cross(Vector3.UP).normalized() * data.speed * (1.0 if get_instance_id() % 2 else -1.0) + dir * (dist - 2.6)
		goal.y += sin(_orbit * 2.0) * 1.4 + (0.6 if dist > 2.0 else 0.0)
		_steer(goal, delta)
	elif data.ai == "hopper":
		if is_on_floor():
			_steer(Vector3.ZERO, delta)
			if t > 0.5:
				t = 0.0
				velocity = Vector3(dir.x, 0, dir.z).normalized() * data.speed * 1.25 + Vector3.UP * 4.6
				rig.pop()
				Sfx.at("saut_slime", center(), -9.0)
	else:
		var push := Vector3.ZERO
		if _cooldown > 0.0 and dist < data.reach + 0.8:
			push = -dir * 0.8 + dir.cross(Vector3.UP) * (0.8 if get_instance_id() % 2 else -0.8)
			dir = push
		var before := Vector2(velocity.x, velocity.z).length()
		_steer(Vector3(dir.x, 0, dir.z).normalized() * data.speed, delta)
		# Bloqué par une marche : petit bond.
		_stuck = _stuck + delta if before < data.speed * 0.3 and _cooldown <= 0.0 else 0.0
		if _stuck > 0.25 and is_on_floor():
			velocity.y = 5.2
			_stuck = 0.0
	_turn(to if dist < 4.0 else dir, delta)


func _steer(v: Vector3, delta: float) -> void:
	var k := 1.0 - exp(-(7.0 if data.ai != "flyer" else 4.0) * delta)
	velocity.x = lerpf(velocity.x, v.x, k)
	velocity.z = lerpf(velocity.z, v.z, k)
	if data.ai == "flyer":
		velocity.y = lerpf(velocity.y, v.y, k)


func _turn(dir: Vector3, delta: float) -> void:
	yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-9.0 * delta))


func hurt(dmg: int, from: Vector3, force: float, crit := false) -> void:
	if state == State.DEAD:
		return
	if _doomed:
		return
	hp -= dmg
	var dir := (center() - from).normalized()
	if mine:
		_knock = dir * force / maxf(1.0, data.radius * 3.0)
		velocity += Vector3(dir.x, 0.25, dir.z) * force * (0.7 if data.height < 1.0 else 0.4)
	else:
		sync.forward(self, "frappe", [dmg, from, force, crit])
	rig.hit()
	Events.damage_dealt.emit(center() + Vector3.UP * 0.3, dmg, crit)
	Fx.burst("glu", center(), -dir, _blood())
	Sfx.at("impact", center(), -1.0, 0.85 if crit else 1.0)
	if not mine:
		return
	if hp <= 0.0:
		_die(dir)
	elif state != State.STAGGER and (state != State.WINDUP or crit or data.height < 1.0):
		_go(State.HURT)


func stagger(from := Vector3.INF) -> void:
	if from == Vector3.INF:
		from = _player.global_position if _player else global_position
	if not mine:
		sync.forward(self, "sonne", [from])
		rig.hit()
		return
	_go(State.STAGGER)
	velocity = Vector3.ZERO
	_knock = (global_position - from).normalized() * 4.0
	rig.hit()


func _blood() -> Color:
	return {"slime": Color(0.4, 0.9, 0.5), "squelette": Color(0.9, 0.86, 0.72), "zombie": Color(0.35, 0.45, 0.25)}.get(id, Color(0.55, 0.08, 0.08))


## Chez le gardien : le butin est tiré ici, puis l'hôte annonce la mort à tout le monde.
func _die(dir: Vector3) -> void:
	_doomed = true
	var loot := []
	for k: String in data.drop:
		if randf() < data.drop[k]:
			loot.append(PlaceState.loot_at(k, center(), Vector3.UP))
	for i in int(data.coins) + randi() % 2:
		loot.append(PlaceState.loot_at("or", center(), Vector3.UP))
	var where: String = get_parent().place if "place" in get_parent() else ""
	if net_id < 0:
		PlaceState.drop(where, loot)
		fall(dir)
	else:
		Shared.ask("mort", {"lieu": where, "n": str(net_id), "dir": [dir.x, dir.y, dir.z], "objets": loot})


## Chez tout le monde.
func fall(dir: Vector3) -> void:
	if state == State.DEAD:
		return
	_go(State.DEAD)
	remove_from_group("monstre_actif")
	remove_from_group("monstre")
	collision_layer = 0
	Sfx.at("mort_" + ("os" if id == "squelette" else "bete"), center(), -2.0)
	Game.bestiary[id] = Game.bestiary.get(id, 0) + 1
	Events.mob_killed.emit(id, center())
	set_physics_process(false)
	rig.die(dir)
