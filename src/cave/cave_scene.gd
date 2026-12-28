class_name CaveScene
extends Node3D
## Une descente : assemble la grotte, le joueur, les filons, les monstres, les lumières et l'ambiance d'une strate.

var index := 0
var world: CaveWorld
var player: Player
var env: Environment
## Nom du lieu, commun à tous les joueurs : voir PlaceState.
var place := "grotte:0"
var mob_sync: MobSync
## Choses de la grotte qui ont un état commun : clé -> nœud.
var _tracked := {}


func setup(stratum: int) -> void:
	index = stratum
	place = "grotte:%d" % stratum


func _ready() -> void:
	var data: Dictionary = Db.STRATA[index]
	Shared.ask("profondeur", {"i": index})
	_environment(data)
	world = CaveWorld.new()
	add_child(world)
	world.setup(index, PlaceState.seed_of(place))
	world.preload_digs(PlaceState.digs(place))
	add_child(Fx.new())
	player = Player.new()
	add_child(player)
	player.cave = world
	player.in_cave = true
	var l := world.layout
	var first: Vector3 = l.rooms[1].floor - l.start
	player.place(l.ground(l.start + first.normalized() * 1.2) + Vector3.UP * 0.35, atan2(-first.x, -first.z))
	world.focus = l.start
	var budget := LightBudget.new()
	budget.focus = func() -> Vector3: return player.head.global_position
	budget.visible_test = world.is_seen
	add_child(budget)
	_props(l, data)
	mob_sync = MobSync.new()
	mob_sync.world = world
	mob_sync.player = player
	add_child(mob_sync)
	for i in l.mobs.size():
		var m: Dictionary = l.mobs[i]
		if PlaceState.is_dead(place, i):
			continue
		var mob := Mob.create(m.id, index, world)
		mob.position = m.pos + (Vector3.UP * 1.6 if Db.MOBS[m.id].ai == "flyer" else Vector3.UP * 0.15)
		add_child(mob)
		mob_sync.add(mob, i)
	add_child(_dust(data.glow))
	Shared.changed.connect(_on_shared)
	Sfx.loop("musique", "ambiance_%d" % mini(index, 4), -12.0)


## L'hôte a accepté un changement, le nôtre ou celui d'un autre.
func _on_shared(k: String, path: Array) -> void:
	if k != PlaceState.KEY or path.size() < 2 or path[0] != place:
		return
	match path[1]:
		"creuse":
			var d: Array = PlaceState.digs(place)[-1]
			var p := PlaceState.vec(d)
			world.dig(p, d[3])
			if d[4] != Net.me():
				Fx.burst("roche", p, Vector3.UP, Color(0.5, 0.48, 0.45))
				Sfx.at("roche", p, -5.0)
		"coups":
			var o: Variant = _tracked.get(path[2])
			if is_instance_valid(o):
				o.sync(PlaceState.left(place, path[2], 0.0))
		"morts":
			var m: Variant = mob_sync.mobs.get(int(path[2]))
			if is_instance_valid(m):
				m.fall(PlaceState.vec(Shared.at(k, path)))
		"faits":
			_done(path[2])


func _done(k: String) -> void:
	var n: Variant = _tracked.get(k)
	if not is_instance_valid(n):
		return
	if n is Camp:
		n.light_up()
	else:
		n.queue_free()


func _environment(data: Dictionary) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = data.fog * 0.35
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = data.ambient
	env.ambient_light_energy = 1.0
	# Rendu d'illustration : pas de courbe photo, ombres lisibles et colorées, brume pâle.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.volumetric_fog_density = 0.028
	env.volumetric_fog_albedo = data.fog
	env.volumetric_fog_emission = data.fog
	env.volumetric_fog_emission_energy = 0.05
	env.volumetric_fog_anisotropy = 0.3
	env.volumetric_fog_length = 36.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.3
	env.fog_light_color = data.fog * 0.6
	env.fog_density = 0.035
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	Settings.tune(env)
	Events.settings_changed.connect(func() -> void: Settings.tune(env))
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _props(l: CaveLayout, data: Dictionary) -> void:
	for i in l.ores.size():
		var o: Dictionary = l.ores[i]
		var ore := Ore.new()
		ore.place = place
		ore.key = "f%d" % i
		if PlaceState.left(place, ore.key, 1.0) <= 0.0:
			ore.free()
			continue
		_tracked[ore.key] = ore
		ore.setup(o.metal, o.pos, o.normal)
		ore.add_to_group("filon")
		add_child(ore)
	# Remontée
	var up := l.march(l.start + Vector3.UP, Vector3.UP, 12.0)
	var rope_top: Vector3 = up.pos if up else l.start + Vector3.UP * 5.0
	# Décalée du centre pour ne pas couper le puits de lumière.
	var foot := l.ground(l.start - Vector3(l.rooms[1].floor - l.start).normalized() * 1.6)
	var rope := Assets.node("grotte", "corde", self, foot)
	rope.scale.y = maxf(0.5, (rope_top.y - l.start.y + 0.4) / 6.5)
	Interactable.make(self, foot + Vector3.UP, Vector3(0.8, 2.2, 0.8), "Remonter à la forge", func(_p: Player) -> void: Events.request_scene.emit("forge", {"alive": true}))
	# Descente
	var hole := l.ground(l.exit)
	Assets.node("grotte", "puits", self, hole)
	Flicker.make(self, hole + Vector3(0, 0.6, 0), data.glow, 1.2, 5.0, 2.0)
	if index < Db.STRATA.size() - 1:
		Interactable.make(self, hole + Vector3.UP * 0.5, Vector3(1.6, 1.4, 1.6), "Descendre : %s" % Db.STRATA[index + 1].name, func(_p: Player) -> void: Events.request_scene.emit("grotte", {"stratum": index + 1}))
	else:
		Interactable.make(self, hole + Vector3.UP * 0.5, Vector3(1.6, 1.4, 1.6), "Écouter ce qui respire en bas…", func(_p: Player) -> void: Events.toast.emit("Pas encore. Mais ça t'a entendu.", Color(1, 0.5, 0.3)))
	var camp := Camp.new()
	camp.position = l.ground(l.camp)
	camp.place = place
	add_child(camp)
	_tracked["camp"] = camp
	if PlaceState.done(place, "camp"):
		camp.light_up()
	# Puits de lumière : la vedette du brouillard volumétrique.
	for s in l.shafts:
		var top := l.march(s + Vector3.UP * 1.0, Vector3.UP, 14.0)
		if top.is_empty():
			continue
		var sp := SpotLight3D.new()
		sp.position = top.pos + Vector3.DOWN * 0.5
		sp.rotation = Vector3(-PI * 0.5 + 0.16, float(hash(s) % 628) * 0.01, 0)
		sp.spot_range = 14.0
		sp.shadow_bias = 0.1
		sp.spot_angle = 25.0
		sp.spot_angle_attenuation = 0.6
		sp.spot_attenuation = 0.6
		sp.light_color = data.fog.lerp(Color(0.85, 0.93, 1.0), 0.5) if index < 4 else Color(1.0, 0.45, 0.2)
		sp.light_energy = 9.0
		sp.light_volumetric_fog_energy = 4.0
		add_child(sp)
		LightBudget.register(sp)
	# Torches le long du chemin : les anciens mineurs ont balisé la voie principale.
	var n := 0
	for r in l.rooms:
		if r.kind == "start" or (r.kind == "salle" and n % 2 == 0):
			_torch(l, r)
		n += 1
		if r.from >= 0 and r.id % 2 == 1:
			_strut(l, l.rooms[r.from].floor, r.floor)
		if r.kind != "start" and r.kind != "camp":
			_glow_light(l, r, data)


func _torch(l: CaveLayout, r: Dictionary) -> void:
	for k in 6:
		var a: float = r.id * 2.3 + k * 1.1
		var hit := l.march(r.floor + Vector3.UP * 1.7, Vector3(cos(a), 0, sin(a)))
		if hit.is_empty() or absf(hit.normal.y) > 0.6:
			continue
		var p: Vector3 = hit.pos + hit.normal * 0.14
		var t := Assets.node("grotte", "torche", self, p)
		var out := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
		t.basis = Basis(Vector3.UP.cross(out).normalized(), 0.38)
		var tip := p + t.basis.y * 0.26
		var f := Camp.flames(0.13)
		f.position = tip - Vector3.UP * 0.04
		add_child(f)
		Flicker.make(self, tip + Vector3.UP * 0.12 + out * 0.1, Color(1.0, 0.76, 0.50), 1.5, 7.5, 1.0)
		return


func _strut(l: CaveLayout, a: Vector3, b: Vector3) -> void:
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	for t: float in [0.42, 0.58, 0.5]:
		var c := a.lerp(b, t)
		if l.sample(c + Vector3.UP * 0.9) > -0.4:
			continue
		var g := l.ground(c)
		Assets.node("grotte", "etai", self, g, atan2(dir.x, dir.z)).scale = Vector3.ONE * 0.95
		return


## Lueur d'ambiance colorée (champignons, cristaux, braises) : petite lampe sans ombre.
func _glow_light(l: CaveLayout, r: Dictionary, data: Dictionary) -> void:
	var a: float = r.id * 4.1
	var hit := l.march(r.floor + Vector3.UP * 0.5, Vector3(cos(a), -0.05, sin(a)))
	if hit.is_empty():
		return
	var o := OmniLight3D.new()
	o.position = hit.pos + hit.normal * 0.6 + Vector3.UP * 0.2
	o.light_color = data.glow
	o.light_energy = 1.1
	o.omni_range = 6.0
	o.light_volumetric_fog_energy = 1.5
	add_child(o)
	LightBudget.register(o, false)
	for k in 5:
		var g := l.ground(o.position + Vector3(cos(k * 1.3 + a), 0.3, sin(k * 1.3 + a)) * (0.35 + 0.2 * (k % 3)))
		var piece: String = ["champi_a", "champi_b", "crane", "cristal", "cristal"][index]
		var m := Assets.node("grotte", piece, self, g, k * 2.0)
		m.scale = Vector3.ONE * (0.8 + 0.5 * float((k * 7) % 5) / 5.0)
		m.visibility_range_end = 28.0
	# Tiré de la graine, pas du hasard : tous les joueurs voient les mêmes cueillettes.
	var k_ := "cueillette%d" % r.id
	if hash(Vector2i(l.seed_value, r.id)) % 10 < 6 and index < 3 and not PlaceState.done(place, k_):
		Interactable.make(self, o.position, Vector3(1.4, 1.0, 1.4), "Cueillir", func(_p: Player) -> void: pass).set_meta("cueillette", true)
		var it: Interactable = get_child(get_child_count() - 1)
		_tracked[k_] = it
		var where := it.global_position
		it.action = func(_p: Player) -> void:
			PlaceState.do_once(place, k_, func(first: Variant) -> void:
				if first and is_inside_tree():
					Pickup.drop(self, "champignon", where, Vector3.UP)
					Sfx.at("ramasse", where, -6.0))


## Poussière en suspension qui suit le joueur ; accroche la lumière de la lanterne.
func _dust(glow: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 130
	p.lifetime = 7.0
	p.preprocess = 6.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3.ONE * -9, Vector3.ONE * 18)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(7, 3, 7)
	m.gravity = Vector3(0, -0.015, 0)
	m.initial_velocity_min = 0.02
	m.initial_velocity_max = 0.14
	m.spread = 180
	m.scale_min = 0.4
	m.scale_max = 1.3
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.016
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = Fx._blob()
	mat.albedo_color = Color(1, 0.95, 0.85, 0.7)
	mat.emission_enabled = true
	mat.emission = glow * 0.35
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 0.25
	mat.distance_fade_max_distance = 0.8
	q.material = mat
	p.draw_pass_1 = q
	p.set_script(load("res://src/fx/follow_player.gd"))
	return p

