class_name Player
extends CharacterBody3D
## Raty, gobelin forgeron. Déplacement nerveux : course, saut variable, glissade, ruée, escalade de rebord.
## Tout est tolérant (coyote, tampons d'entrée) pour être confortable à la manette.

const EYE := 1.02
const HEIGHT := 1.2
const RADIUS := 0.30
const WALK := 4.3
const RUN := 6.9
const CROUCH := 2.3
const ACCEL := 58.0
const FRICTION := 46.0
const AIR_ACCEL := 20.0
const GRAVITY := 17.0
const JUMP := 6.1
const COYOTE := 0.12
const BUFFER := 0.14
const DASH_SPEED := 14.0
const DASH_TIME := 0.17
const SLIDE_BOOST := 9.4
const PARRY_WINDOW := 0.20

enum Tool { PICK, WEAPON }

var hp := 100.0
var stamina := 100.0
var frozen := false
var tool := Tool.PICK
var quick := "ration"
var buffs := {}
var cave: CaveWorld
var in_cave := false
var dead := false

var head: Node3D
var cam: Camera3D
var hands: Viewmodel
var lamp: OmniLight3D

var _col: CollisionShape3D
var _capsule := CapsuleShape3D.new()
var _yaw := 0.0
var _pitch := 0.0
var _coyote := 0.0
var _jump_buf := 0.0
var _jumped := false
var _air_jumps := 0
var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector3.ZERO
var _slide_t := 0.0
var _slide_dir := Vector3.ZERO
var _crouch := 0.0
var _mantle_t := -1.0
var _mantle_a := Vector3.ZERO
var _mantle_b := Vector3.ZERO
var _attack_t := -1.0
var _attack_len := 0.4
var _attack_hit := 0.16
var _attack_done := false
var _attack_buf := 0.0
var _combo := 0
var _combo_t := 0.0
var _block_t := -1.0
var _stam_delay := 0.0
var _invuln := 0.0
var _bob := 0.0
var _step := 0.0
var _land := 0.0
var _land_v := 0.0
var _tilt := 0.0
var _shake := 0.0
var _kick := Vector3.ZERO
var _fall_v := 0.0
var _was_floor := true
var _sprinting := false
var _use_t := -1.0
var _swap_buf := false
var _regen_wait := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	_capsule.radius = RADIUS
	_capsule.height = HEIGHT
	_col = CollisionShape3D.new()
	_col.shape = _capsule
	_col.position.y = HEIGHT * 0.5
	add_child(_col)
	head = Node3D.new()
	head.position.y = EYE
	# La tête suit l'image, pas la physique : la visée n'a aucune latence.
	head.top_level = true
	head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(head)
	cam = Camera3D.new()
	cam.near = 0.04
	cam.far = 90.0
	cam.fov = Settings.fov
	head.add_child(cam)
	# Trait à l'encre : un quad plein écran devant la caméra.
	var ink := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var im := ShaderMaterial.new()
	im.shader = load("res://shaders/encre.gdshader")
	im.render_priority = 100
	quad.material = im
	ink.mesh = quad
	ink.extra_cull_margin = 16384.0
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.position.z = -1.0
	cam.add_child(ink)
	hands = Viewmodel.new()
	hands.player = self
	cam.add_child(hands)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.87, 0.68)
	lamp.light_energy = 1.5
	lamp.omni_attenuation = 1.25
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.04
	lamp.light_volumetric_fog_energy = 0.55
	lamp.position = Vector3(-0.34, -0.12, -0.35)
	cam.add_child(lamp)
	# Les mains sont sur leur propre calque : la lanterne toute proche les brûlerait.
	lamp.light_cull_mask = 0xFFFFF & ~2
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.93, 0.80)
	fill.light_energy = 0.9
	fill.omni_range = 1.6
	fill.light_cull_mask = 2
	fill.light_volumetric_fog_energy = 0.0
	fill.position = Vector3(-0.1, 0.35, 0.1)
	cam.add_child(fill)
	add_to_group("joueur")
	refresh_stats()
	hp = max_hp()
	stamina = max_stamina()
	Events.shake.connect(func(a: float) -> void: _shake = minf(1.0, _shake + a))
	Events.upgraded.connect(func(_id: String) -> void: refresh_stats())
	Events.settings_changed.connect(func() -> void: cam.fov = Settings.fov)


func refresh_stats() -> void:
	lamp.omni_range = Game.stat("lanterne") * (1.4 if buffs.has("lueur") else 1.0)
	hands.refresh()


func max_hp() -> float:
	return Game.stat("armure")


func max_stamina() -> float:
	return Game.stat("bottes") * (2.0 if buffs.has("vigueur") else 1.0)


func place(p: Vector3, yaw: float) -> void:
	global_position = p
	_yaw = yaw
	_pitch = 0.0
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	head.global_position = p + Vector3.UP * EYE
	head.rotation = Vector3(0, yaw, 0)


func look_dir() -> Vector3:
	return -cam.global_basis.z


func face(target: Vector3) -> void:
	var d := target - head.global_position
	_yaw = atan2(-d.x, -d.z)
	_pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _unhandled_input(event: InputEvent) -> void:
	if frozen or dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := 0.0021 * Settings.mouse_sens
		_yaw -= event.relative.x * s
		_pitch = clampf(_pitch - event.relative.y * s * (-1.0 if Settings.invert_y else 1.0), -1.5, 1.5)
	elif event.is_action_pressed("jump"):
		_jump_buf = BUFFER
	elif event.is_action_pressed("dash"):
		_try_dash()
	elif event.is_action_pressed("swap"):
		_swap()
	elif event.is_action_pressed("attack"):
		_attack_buf = 0.18
	elif event.is_action_pressed("lantern"):
		lamp.visible = not lamp.visible
		Sfx.ui("clic", -8.0)
	elif event.is_action_pressed("use_item"):
		_use_quick()
	elif event.is_action_pressed("next_item"):
		_cycle_quick()
	elif event.is_action_pressed("interact"):
		var t := _find_interact()
		if t:
			t.interact(self)


func _process(delta: float) -> void:
	if not frozen and not dead:
		_stick_look(delta)
		_update_prompt()
	_update_camera(delta)
	if cave:
		cave.focus = head.global_position


func _stick_look(delta: float) -> void:
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if v == Vector2.ZERO:
		return
	# Courbe : précis au centre, rapide au bord.
	var m := v.length()
	v = v / m * pow(m, 1.9)
	var speed := 3.6 * Settings.stick_sens
	if Settings.aim_assist and _target_near():
		speed *= 0.6
	_yaw -= v.x * speed * delta
	_pitch = clampf(_pitch - v.y * speed * 0.72 * delta * (-1.0 if Settings.invert_y else 1.0), -1.5, 1.5)


func _target_near() -> bool:
	for m in get_tree().get_nodes_in_group("monstre_actif"):
		var d: Vector3 = m.center() - head.global_position
		if d.length() < 6.0 and d.normalized().dot(look_dir()) > 0.95:
			return true
	return false


func _update_camera(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	var pos := get_global_transform_interpolated().origin
	_crouch = move_toward(_crouch, 1.0 if _is_low() else 0.0, delta * 9.0)
	# Pas borné : un ressort intégré sur une image trop longue diverge.
	var dt := minf(delta, 0.033)
	_land_v += (-_land * 190.0 - _land_v * 17.0) * dt
	_land = clampf(_land + _land_v * dt, -0.6, 0.3)
	var bob := Vector3.ZERO
	if is_on_floor() and _slide_t <= 0.0:
		_bob += delta * flat * 1.75
		var amp := clampf(flat / RUN, 0.0, 1.0)
		bob = Vector3(cos(_bob) * 0.022, -absf(sin(_bob)) * 0.045, 0) * amp
	head.global_position = pos + Vector3.UP * (EYE - 0.45 * smoothstep(0.0, 1.0, _crouch) + _land)
	head.rotation = Vector3(0, _yaw, 0)
	var strafe := Input.get_axis("move_left", "move_right") if not frozen else 0.0
	_tilt = lerpf(_tilt, -strafe * 0.018 - (0.05 if _slide_t > 0.0 else 0.0), 1.0 - exp(-9.0 * delta))
	_shake = maxf(0.0, _shake - delta * 2.4)
	var s := _shake * _shake * Settings.shake
	var t := Time.get_ticks_msec() * 0.001
	_kick = _kick.lerp(Vector3.ZERO, 1.0 - exp(-11.0 * delta))
	cam.position = bob
	cam.rotation = Vector3(_pitch + s * 0.06 * sin(t * 47.0), s * 0.05 * sin(t * 39.0 + 1.0), _tilt + s * 0.05 * sin(t * 43.0 + 2.0)) + _kick
	var want := Settings.fov + (7.0 if _sprinting else 0.0) + (12.0 if _dash_t > 0.0 else 0.0) + (8.0 if _slide_t > 0.0 else 0.0)
	cam.fov = lerpf(cam.fov, want, 1.0 - exp(-10.0 * delta))
	lamp.light_energy = 1.5 * (1.0 + 0.07 * sin(t * 11.0) + 0.05 * sin(t * 23.0))


func _is_low() -> bool:
	return _slide_t > 0.0 or (Input.is_action_pressed("crouch") and not frozen) or (_crouch > 0.5 and _blocked_above())


func _blocked_above() -> bool:
	return test_move(global_transform, Vector3.UP * 0.45) and is_on_floor()


func _physics_process(delta: float) -> void:
	if dead:
		velocity.y -= GRAVITY * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	# Tant que la grotte sous les pieds n'est pas chargée, on ne tombe pas dans le vide.
	if cave and not cave.is_loaded(global_position + Vector3.UP * 0.3):
		return
	_timers(delta)
	if _mantle_t >= 0.0:
		_do_mantle(delta)
		return
	var input := Vector2.ZERO if frozen else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_y := Basis(Vector3.UP, _yaw)
	var wish := basis_y * Vector3(input.x, 0, input.y)
	var on_floor := is_on_floor()
	var low := _is_low()
	_resize(low)
	_sprint_logic(input, low)
	if on_floor:
		_coyote = COYOTE
		_jumped = false
		_air_jumps = 1 if buffs.has("rebond") else 0
	if _dash_t > 0.0:
		velocity = _dash_dir * DASH_SPEED * (0.55 + 0.45 * _dash_t / DASH_TIME)
	else:
		_move(wish, on_floor, low, delta)
		if not on_floor:
			# Montée flottante, chute plus lourde ; relâcher le saut l'écourte.
			var g := GRAVITY * (1.55 if velocity.y < 0.0 else (1.9 if _jumped and not Input.is_action_pressed("jump") else 1.0))
			velocity.y = maxf(velocity.y - g * delta, -26.0)
	if _jump_buf > 0.0 and not frozen:
		if _coyote > 0.0:
			_jump(1.0)
		elif _air_jumps > 0:
			_air_jumps -= 1
			_jump(0.95)
	_fall_v = velocity.y
	move_and_slide()
	if not is_on_floor() and input.y < -0.3 and velocity.y < 3.5:
		_try_mantle()
	if is_on_floor() and not _was_floor:
		_landed()
	_was_floor = is_on_floor()
	_footsteps(delta)
	if global_position.y < -400.0:
		hurt(9999, global_position)


func _timers(delta: float) -> void:
	_coyote -= delta
	_jump_buf -= delta
	_dash_t -= delta
	_dash_cd -= delta
	_invuln -= delta
	_combo_t -= delta
	_attack_buf -= delta
	_stam_delay -= delta
	if _slide_t > 0.0:
		_slide_t -= delta
	if _stam_delay <= 0.0:
		stamina = minf(max_stamina(), stamina + 38.0 * delta)
	for b: String in buffs.keys():
		buffs[b] -= delta
		if buffs[b] <= 0.0:
			buffs.erase(b)
			refresh_stats()
			Events.toast.emit("%s : terminé" % Db.BUFFS[b].get_slice(" :", 0), Color(0.7, 0.7, 0.7))
	_combat(delta)
	if _use_t >= 0.0:
		_use_t -= delta
		if _use_t < 0.0:
			_finish_use()


func _sprint_logic(input: Vector2, low: bool) -> void:
	if Input.is_action_just_pressed("sprint") and Controls.pad:
		_sprinting = not _sprinting
	elif not Controls.pad:
		_sprinting = Input.is_action_pressed("sprint")
	if input.y > -0.3 or frozen or low or stamina <= 0.0 or _block_t >= 0.0:
		_sprinting = false
	if Input.is_action_just_pressed("crouch") and not frozen and is_on_floor() and Vector2(velocity.x, velocity.z).length() > WALK + 0.5 and _slide_t <= 0.0:
		_slide_t = 0.62
		_slide_dir = Vector3(velocity.x, 0, velocity.z).normalized()
		velocity = _slide_dir * SLIDE_BOOST
		Sfx.at("glisse", global_position, -6.0)


func _move(wish: Vector3, on_floor: bool, low: bool, delta: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	if _slide_t > 0.0 and on_floor:
		# Les pentes entretiennent la glissade.
		var slope := get_floor_normal()
		flat += Vector3(slope.x, 0, slope.z) * 22.0 * delta
		flat = flat.move_toward(Vector3.ZERO, 7.5 * delta) + wish * 5.0 * delta
	else:
		var speed := CROUCH if low else (RUN if _sprinting else WALK)
		if _block_t >= 0.0 or _use_t >= 0.0:
			speed *= 0.55
		if _sprinting and on_floor:
			_spend(11.0 * delta, 0.35)
		var target := wish * speed
		if on_floor:
			flat = flat.move_toward(target, (ACCEL if wish.length() > 0.05 else FRICTION) * delta)
		elif wish.length() > 0.05:
			flat = flat.move_toward(target.normalized() * maxf(target.length(), minf(flat.length(), RUN + 2.0)), AIR_ACCEL * delta)
	velocity.x = flat.x
	velocity.z = flat.z


func _spend(v: float, delay := 0.6) -> void:
	stamina = maxf(0.0, stamina - v)
	_stam_delay = maxf(_stam_delay, delay)


func _jump(k: float) -> void:
	_jump_buf = 0.0
	_coyote = 0.0
	_jumped = true
	if _slide_t > 0.0:
		velocity += _slide_dir * 1.2
		_slide_t = 0.0
	velocity.y = JUMP * k
	_land_v += 0.5
	Sfx.at("saut", global_position, -9.0)


func _try_dash() -> void:
	if _dash_cd > 0.0 or stamina < 12.0:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.length() < 0.2:
		input = Vector2(0, 1)
	_dash_dir = Basis(Vector3.UP, _yaw) * Vector3(input.x, 0, input.y).normalized()
	_dash_t = DASH_TIME
	_dash_cd = 0.55
	_invuln = maxf(_invuln, 0.24)
	_slide_t = 0.0
	_spend(22.0)
	hands.impulse(Vector3(-input.x * 1.2, -0.5, -input.y * 1.4))
	Sfx.at("ruee", global_position, -5.0)
	Controls.rumble(0.3, 0.0, 0.08)


func _resize(low: bool) -> void:
	var h := 0.72 if low else HEIGHT
	if not is_equal_approx(_capsule.height, h):
		_capsule.height = h
		_col.position.y = h * 0.5


func _try_mantle() -> void:
	var fwd := Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3.UP * 0.75
	var q := PhysicsRayQueryParameters3D.create(chest, chest + fwd * 0.65, 1)
	if space.intersect_ray(q).is_empty():
		return
	var top := global_position + Vector3.UP * (HEIGHT + 0.75) + fwd * 0.72
	q = PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 1.35, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.6:
		return
	var goal: Vector3 = hit.position + Vector3.UP * 0.03
	var shape := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = RADIUS * 0.8
	shape.shape = s
	shape.collision_mask = 1
	shape.transform.origin = goal + Vector3.UP * 0.6
	if not space.intersect_shape(shape, 1).is_empty():
		return
	_mantle_t = 0.0
	_mantle_a = global_position
	_mantle_b = goal
	hands.play("grimpe", 0.34)
	Sfx.at("saut", global_position, -8.0, 0.8)


func _do_mantle(delta: float) -> void:
	_mantle_t += delta / 0.28
	var t := minf(_mantle_t, 1.0)
	var up := ease(minf(t * 1.5, 1.0), 0.4)
	var fw := smoothstep(0.35, 1.0, t)
	global_position = Vector3(lerpf(_mantle_a.x, _mantle_b.x, fw), lerpf(_mantle_a.y, _mantle_b.y, up), lerpf(_mantle_a.z, _mantle_b.z, fw))
	if t >= 1.0:
		_mantle_t = -1.0
		velocity = Basis(Vector3.UP, _yaw) * Vector3.FORWARD * 3.0


func _landed() -> void:
	var v := -_fall_v
	_land_v -= clampf(v * 0.16, 0.15, 2.4)
	hands.impulse(Vector3(0, -v * 0.12, 0))
	Sfx.at("pas", global_position, -8.0 + minf(v, 12.0) * 0.8, 0.8)
	if v > 6.0:
		Fx.burst("poussiere", global_position, Vector3.UP, Color(0.6, 0.55, 0.5))
	if v > 15.0:
		hurt((v - 15.0) * 6.0, global_position + Vector3.DOWN)


func _footsteps(delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or v < 1.0 or _slide_t > 0.0:
		return
	_step += v * delta
	if _step > 1.75:
		_step = 0.0
		Sfx.at("pas", global_position, -17.0 if _crouch > 0.5 else (-9.0 if _sprinting else -13.0), 1.0, 0.16)
		Events.noise_made.emit(global_position, 2.0 if _crouch > 0.5 else (11.0 if _sprinting else 6.0))


# ------------------------------------------------------------------ combat & minage

func _swap() -> void:
	if _attack_t >= 0.0:
		_swap_buf = true
		return
	tool = Tool.WEAPON if tool == Tool.PICK else Tool.PICK
	hands.swap()
	Sfx.ui("degaine", -10.0)


func _combat(delta: float) -> void:
	var blocking := Input.is_action_pressed("block") and not frozen and _attack_t < 0.0 and _use_t < 0.0 and stamina > 0.0
	if blocking:
		_block_t = maxf(_block_t, 0.0) + delta
	else:
		_block_t = -1.0
	hands.blocking = blocking
	if _attack_t >= 0.0:
		_attack_t += delta
		if not _attack_done and _attack_t >= _attack_hit:
			_attack_done = true
			_strike()
		if _attack_t >= _attack_len:
			_attack_t = -1.0
			if _swap_buf:
				_swap_buf = false
				_swap()
	var want := _attack_buf > 0.0 or (Input.is_action_pressed("attack") and tool == Tool.PICK)
	if want and _attack_t < 0.0 and not frozen and not blocking and _use_t < 0.0:
		_attack_buf = 0.0
		_start_attack()


func _start_attack() -> void:
	_attack_t = 0.0
	_attack_done = false
	if tool == Tool.PICK:
		_attack_len = 0.46 - 0.02 * Game.levels["pioche"]
		_attack_hit = 0.20
		hands.play("mine", _attack_len)
	else:
		_combo = (_combo + 1) % 3 if _combo_t > 0.0 else 0
		_attack_len = [0.32, 0.32, 0.46][_combo]
		_attack_hit = [0.11, 0.11, 0.17][_combo]
		_combo_t = _attack_len + 0.35
		hands.play(["taille", "revers", "estoc"][_combo], _attack_len)
		_spend([6.0, 6.0, 11.0][_combo], 0.45)
		if is_on_floor():
			velocity += Basis(Vector3.UP, _yaw) * Vector3.FORWARD * [1.6, 1.6, 4.5][_combo]
	Sfx.at("souffle", head.global_position, -9.0, 0.85 if tool == Tool.PICK else 1.15)


func _strike() -> void:
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var dir := look_dir()
	var pick := tool == Tool.PICK
	# 1) monstres : volume généreux devant soi
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.75 if pick else 0.95
	q.shape = s
	q.transform.origin = from + dir * (1.15 if pick else 1.35) + Vector3.DOWN * 0.2
	q.collision_mask = 4
	var hits := 0
	for h in space.intersect_shape(q, 6):
		var mob: Object = h.collider
		if not mob.has_method("hurt"):
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, mob.center(), 1)).is_empty():
			continue
		var crit: bool = _combo == 2 or mob.vulnerable()
		var dmg := Game.stat("arme") * (0.55 if pick else 1.0) * (1.75 if crit else 1.0) * randf_range(0.92, 1.08)
		mob.hurt(roundi(dmg), global_position, 7.5 if crit else 4.5, crit)
		hits += 1
		if pick:
			break
	if hits > 0:
		_impact(0.28 if _combo == 2 else 0.18, 0.055 if _combo == 2 else 0.035)
		return
	# 2) minerai puis roche : visée précise
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir * 2.7, 1 | 16)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return
	Events.noise_made.emit(hit.position, 9.0)
	if hit.collider.has_method("mine"):
		if pick:
			var strong: bool = hit.collider.mine(hit.position, dir)
			_impact(0.32 if strong else 0.2, 0.06 if strong else 0.03)
		else:
			Fx.burst("etincelle", hit.position, hit.normal, Color(1, 0.8, 0.4))
			Sfx.at("tinte", hit.position, -4.0)
			_impact(0.1, 0.0)
	elif pick and cave and hit.collider.is_in_group("roche"):
		var r: float = 0.62 + 0.08 * Game.levels["pioche"]
		PlaceState.dig(Net.place(), hit.position - hit.normal * 0.12, r)
		Fx.burst("roche", hit.position, hit.normal, Color(0.5, 0.48, 0.45))
		Sfx.at("roche", hit.position, -3.0)
		_impact(0.2, 0.03)
	else:
		Fx.burst("etincelle", hit.position, hit.normal, Color(1, 0.8, 0.4))
		Sfx.at("tinte", hit.position, -8.0)
		_impact(0.1, 0.0)


func _impact(shake: float, stop: float) -> void:
	Events.shake.emit(shake)
	Events.hit_confirm.emit(stop > 0.05)
	if stop > 0.0:
		Events.hitstop.emit(stop)
	_kick.x -= 0.02
	Controls.rumble(0.25, shake * 2.0, 0.1)


## `mob` facultatif : reçoit la parade.
func hurt(dmg: float, from: Vector3, mob: Object = null) -> void:
	if dead or _invuln > 0.0:
		return
	var facing := look_dir().dot((from - head.global_position).normalized()) > 0.25
	if _block_t >= 0.0 and facing and mob:
		if _block_t < PARRY_WINDOW:
			mob.stagger()
			stamina = minf(max_stamina(), stamina + 18.0)
			hands.play("parade", 0.3)
			Fx.burst("etincelle", cam.global_position + look_dir() * 0.8, -look_dir(), Color(1, 0.9, 0.5))
			Sfx.at("parade", head.global_position, 0.0)
			_impact(0.4, 0.11)
			_invuln = 0.25
			return
		dmg *= 0.3
		_spend(18.0, 0.8)
		Sfx.at("tinte", head.global_position, -2.0, 0.7)
	if buffs.has("costaud"):
		dmg *= 0.65
	hp -= dmg
	_invuln = 0.45
	var side := cam.global_basis.x.dot((from - head.global_position).normalized())
	_kick += Vector3(0.05, 0, -0.09 * side)
	velocity += (global_position - from).normalized() * Vector3(1, 0, 1) * 4.0
	Events.shake.emit(0.45)
	Events.player_hurt.emit(roundi(dmg), from)
	Sfx.ui("aie", -3.0)
	Controls.rumble(0.6, 0.9, 0.2)
	if hp <= 0.0:
		hp = 0.0
		dead = true
		create_tween().tween_property(self, "_pitch", -0.9, 0.7).set_ease(Tween.EASE_IN)
		create_tween().tween_property(cam, "position:y", -0.7, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		Events.player_died.emit()


func heal(v: float) -> void:
	hp = minf(max_hp(), hp + v)


func add_buff(id: String, time: float) -> void:
	buffs[id] = time
	refresh_stats()
	Events.toast.emit(Db.BUFFS[id], Color(1.0, 0.85, 0.5))


# ------------------------------------------------------------------ objets rapides & interaction

func _cycle_quick() -> void:
	var i := Db.QUICK.find(quick)
	for k in range(1, Db.QUICK.size() + 1):
		var id: String = Db.QUICK[(i + k) % Db.QUICK.size()]
		if Game.pouch.get(id, 0) > 0:
			quick = id
			break
	Events.bag_changed.emit()
	Sfx.ui("clic", -10.0)


func _use_quick() -> void:
	if _use_t >= 0.0 or not in_cave:
		return
	if Game.pouch.get(quick, 0) <= 0:
		_cycle_quick()
		if Game.pouch.get(quick, 0) <= 0:
			Events.toast.emit("Plus de provisions", Color(1, 0.6, 0.5))
			return
	var use: String = Db.ITEMS[quick].get("use", "")
	if use == "eat":
		if hp >= max_hp() and not Db.ITEMS[quick].has("buff"):
			Events.toast.emit("Tu n'as pas faim", Color(0.8, 0.8, 0.7))
			return
		_use_t = 0.75
		hands.eat(quick, 0.75)
		Sfx.ui("mange", -6.0)
	elif use == "bomb":
		Game.take(Game.pouch, "bombe")
		var b := Bomb.new()
		get_parent().add_child(b)
		var from := cam.global_position + look_dir() * 0.5
		var speed := look_dir() * 9.0 + Vector3.UP * 2.5 + velocity * 0.5
		b.throw(from, speed, cave)
		Events.gesture.emit("petard", [from, speed])
		hands.play("taille", 0.3)
	elif use == "recall":
		Game.take(Game.pouch, "corde")
		Events.request_scene.emit("forge", {"alive": true})


func _finish_use() -> void:
	var it: Dictionary = Db.ITEMS[quick]
	if Game.take(Game.pouch, quick):
		heal(it.get("heal", 0))
		if it.has("buff"):
			add_buff(it.buff[0], it.buff[1])
		Sfx.ui("soin", -6.0)


func _find_interact() -> Node:
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var dir := look_dir()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 2.6, 1 | 8)
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)
	if hit and hit.collider.has_method("interact") and hit.collider.prompt(self) != "":
		return hit.collider
	var s := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.55
	s.shape = ball
	s.collision_mask = 8
	s.collide_with_areas = true
	s.transform.origin = from + dir * minf(1.3, from.distance_to(hit.position) if hit else 1.3)
	for h in space.intersect_shape(s, 4):
		if h.collider.has_method("interact") and h.collider.prompt(self) != "":
			return h.collider
	return null


var _last_prompt := ""


func _update_prompt() -> void:
	if Engine.get_process_frames() % 4 != 0:
		return
	var t := _find_interact()
	var text: String = t.prompt(self) if t else ""
	if text != _last_prompt:
		_last_prompt = text
		Events.prompt.emit(text, "interact")


## Ce que les autres joueurs voient de nous : voir Avatar.
func net_state() -> Array:
	var f := 0
	f |= Avatar.LOW if _crouch > 0.5 else 0
	f |= Avatar.BLOCK if _block_t >= 0.0 else 0
	f |= Avatar.LAMP if lamp.visible else 0
	f |= Avatar.WEAPON if tool == Tool.WEAPON else 0
	f |= Avatar.DEAD if dead else 0
	f |= Avatar.FLOOR if is_on_floor() else 0
	f |= Avatar.SLIDE if _slide_t > 0.0 else 0
	f |= Avatar.HAMMER if hands.hammer else 0
	return [global_position, _yaw, _pitch, velocity, f, hp / max_hp(), Time.get_ticks_msec() * 0.001]


func freeze(v: bool) -> void:
	frozen = v
	if v:
		_last_prompt = ""
		Events.prompt.emit("", "interact")
