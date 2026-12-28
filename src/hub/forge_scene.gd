class_name ForgeScene
extends Node3D
## La maison : boutique à l'est, forge à l'ouest, cave dessous. Éclairage statique baké, mobilier en kits.
## Les positions du mobilier sont dupliquées dans tools/blender/maison.py (occlusion des lightmaps).

const FURNITURE := [["fourneau", -3.2, 0.06, -3.35, 0], ["soufflet", -4.75, 0.06, -2.9, 90], ["enclume", -2.2, 0, -0.9, 90], ["baquet", -3.9, 0, -0.9, 0], ["etabli", -5.55, 0, 0.7, 90], ["coffre", -0.6, 0, -3.6, 0], ["comptoir", 1.5, 0, -1.4, 90], ["tonneau", 5.5, 0, 3.5, 0], ["tonneau", 5.45, 0, -3.5, 40], ["caisse", 0.7, 0, 3.6, 10], ["caisse", -0.4, 0, 3.6, -8], ["caisse", 0.2, 0.5, 3.6, 30], ["tonneau", -0.6, -2.8, 3.3, 0], ["caisse", -0.5, -2.8, 2.2, 12], ["tonneau", -0.55, -2.8, 0.4, 0]]
const STANDS := [Vector3(2.7, 0, -3.25), Vector3(3.9, 0, -3.25), Vector3(5.0, 0, -3.25), Vector3(2.7, 0, 3.25), Vector3(3.9, 0, 3.25), Vector3(3.8, 0, 0)]
const SPAWN := Vector3(-0.4, 0.05, 0.9)
const CELLAR := Vector3(-3.0, -2.75, -1.6)

var player: Player
var env: Environment
var shop: Shop
var craft: ForgeGame
var fire := 1.0
var _fire_light: Flicker
var _displays: Array = []


func _ready() -> void:
	_environment()
	_house()
	add_child(Fx.new())
	for f: Array in FURNITURE:
		var m := Assets.node("forge", f[0], self, Vector3(f[1], f[2], f[3]), deg_to_rad(f[4]))
		_solid(m, m.mesh.get_aabb())
	for i in STANDS.size():
		var m := Assets.node("forge", "presentoir", self, STANDS[i])
		_solid(m, AABB(Vector3(-0.28, 0, -0.28), Vector3(0.56, 0.8, 0.56)))
		_displays.append(null)
		Interactable.make(self, STANDS[i] + Vector3.UP * 0.95, Vector3(0.7, 0.8, 0.7), _stand_prompt.bind(i), func(p: Player) -> void: Events.open_menu.emit("vitrine", {"slot": i, "scene": self, "player": p}))
	refresh_shelf()
	_lights()
	player = Player.new()
	add_child(player)
	player.lamp.visible = false
	player.tool = Player.Tool.PICK
	player.place(SPAWN, -PI * 0.5)
	shop = Shop.new()
	shop.scene = self
	add_child(shop)
	craft = ForgeGame.new()
	craft.scene = self
	add_child(craft)
	_stations()
	Sfx.loop("musique", "ambiance_forge", -13.0)


func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.85) * 1.4
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.42, 0.36)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.5
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.85, 0.75, 0.62)
	env.volumetric_fog_length = 18.0
	env.volumetric_fog_anisotropy = 0.35
	env.fog_density = 0.0
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.6
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	Settings.tune(env)
	Events.settings_changed.connect(func() -> void: Settings.tune(env))
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _house() -> void:
	var root: Node3D = (load("res://assets/models/maison.glb") as PackedScene).instantiate()
	add_child(root)
	var mats := {}
	# Ordre des surfaces = ordre de TILE dans tools/blender/maison.py.
	var order := ["planches", "pierre", "enduit", "poutre", "roche"]
	for n: String in order:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/maison.gdshader")
		var stem := "humide_mur" if n == "roche" else "maison_" + n
		m.set_shader_parameter("tex_a", load("res://assets/textures/%s_a.webp" % stem))
		m.set_shader_parameter("tex_n", load("res://assets/textures/%s_n.webp" % stem))
		m.set_shader_parameter("lm_jour", load("res://assets/textures/maison_lm_jour.webp"))
		m.set_shader_parameter("lm_feu", load("res://assets/textures/maison_lm_feu.webp"))
		mats[n] = m
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.name != "rampe":
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, mats[order[s]])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.name != "marches":
			var body := StaticBody3D.new()
			body.collision_layer = 1
			var c := CollisionShape3D.new()
			var shape := mi.mesh.create_trimesh_shape()
			shape.backface_collision = true
			c.shape = shape
			body.add_child(c)
			add_child(body)
		if mi.name == "rampe":
			mi.visible = false
	# Mur invisible sur le pas de la porte : la rue n'est pas (encore) un niveau.
	_block(Vector3(6.2, 1.2, 0), Vector3(0.2, 2.6, 1.6))
	_block(Vector3(-3.0, -1.6, -4.2), Vector3(3.0, 2.6, 0.3))


func _block(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	add_child(b)


func _solid(m: Node3D, box: AABB) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(box.size.x, minf(box.size.y, 2.0), box.size.z) * Vector3(0.92, 1, 0.92)
	c.shape = s
	c.position = Vector3(box.get_center().x, box.position.y + s.size.y * 0.5, box.get_center().z)
	b.add_child(c)
	m.add_child(b)


func _lights() -> void:
	_fire_light = Flicker.make(self, Vector3(-3.2, 1.15, -2.35), Color(1.0, 0.48, 0.18), 3.0, 7.0, 1.6)
	var fl := Camp.flames(0.26, 26)
	fl.position = Vector3(-3.2, 0.98, -3.0)
	add_child(fl)
	for p: Vector3 in [Vector3(1.5, 2.15, -1.4), Vector3(3.8, 2.3, 1.6), Vector3(-1.2, 2.2, 1.2), Vector3(-5.6, -1.0, 1.0), Vector3(-0.5, -1.0, -1.4)]:
		var lan := Assets.node("gobelin", "lanterne", self, p + Vector3.UP * 0.14)
		lan.scale = Vector3.ONE * 1.3
		Flicker.make(self, p, Color(1.0, 0.68, 0.38), 1.3, 5.0, 0.8).set_meta("s", false)
	# Jour par la porte et les fenêtres : visible dans la poussière.
	for d: Array in [[Vector3(6.9, 2.2, 0), Vector3(3.0, 0.2, -0.3), 34.0], [Vector3(6.9, 2.6, 2.4), Vector3(3.6, 0.1, 1.6), 24.0], [Vector3(3.7, 2.9, -5.0), Vector3(3.5, 0.2, -1.5), 24.0]]:
		var s := SpotLight3D.new()
		s.light_color = Color(0.75, 0.86, 1.0)
		s.light_energy = 5.0
		s.light_volumetric_fog_energy = 5.0
		s.spot_range = 8.5
		s.spot_angle = d[2]
		s.spot_attenuation = 0.5
		add_child(s)
		s.look_at_from_position(d[0], d[1])
		LightBudget.register(s)
	var g := OmniLight3D.new()
	g.position = Vector3(-3.0, -2.0, -5.0)
	g.light_color = Color(0.25, 0.85, 0.75)
	g.light_energy = 1.4
	g.omni_range = 4.5
	g.light_volumetric_fog_energy = 5.0
	add_child(g)
	LightBudget.register(g, false)
	for i in 5:
		Assets.node("grotte", "champi_a", self, Vector3(-3.7 + i * 0.36, -2.8, -4.4 - 0.5 * (i % 3)), i * 1.7)
	var b := LightBudget.new()
	b.focus = func() -> Vector3: return player.head.global_position
	add_child(b)


func _stations() -> void:
	Interactable.make(self, Vector3(-3.2, 0.95, -2.7), Vector3(1.3, 1.0, 0.9), "Forger", func(p: Player) -> void: Events.open_menu.emit("recettes", {"scene": self, "player": p}))
	Interactable.make(self, Vector3(-5.5, 0.95, 0.7), Vector3(0.9, 0.9, 1.6), "Établi : améliorer l'équipement", func(p: Player) -> void: Events.open_menu.emit("ameliorations", {"player": p}))
	Interactable.make(self, Vector3(0.2, 0.7, 3.4), Vector3(1.8, 1.3, 0.9), "Acheter des provisions", func(p: Player) -> void: Events.open_menu.emit("marchand", {"player": p}))
	Interactable.make(self, Vector3(-0.6, 0.5, -3.4), Vector3(0.9, 0.9, 0.8), "Coffre : réserve et bestiaire", func(p: Player) -> void: Events.open_menu.emit("sac", {"player": p}))
	Interactable.make(self, Vector3(5.9, 1.1, 0), Vector3(0.7, 2.0, 1.4), shop.door_prompt, func(_p: Player) -> void: shop.open_shop())
	Interactable.make(self, Vector3(-3.0, -1.7, -3.6), Vector3(2.0, 2.0, 1.2), "Descendre dans la grotte", func(p: Player) -> void: Events.open_menu.emit("descente", {"player": p}))
	Assets.node("forge", "enseigne", self, Vector3(5.7, 2.45, 0), -PI * 0.5).scale = Vector3.ONE * 0.8


func _stand_prompt(i: int) -> String:
	var it: Variant = Game.shelf[i]
	if it:
		return "%s : %d or" % [Db.craft_name(it), it.price]
	return "Mettre en vitrine" if not Game.crafted.is_empty() else "Présentoir vide"


func refresh_shelf() -> void:
	for i in STANDS.size():
		if _displays[i]:
			_displays[i].queue_free()
			_displays[i] = null
		var it: Variant = Game.shelf[i]
		if it:
			var pivot := Node3D.new()
			pivot.position = STANDS[i] + Vector3.UP * 0.86
			add_child(pivot)
			var m := Assets.craft(it, pivot)
			_pose(m, it.recipe)
			_displays[i] = pivot


## Présentation de chaque type d'objet sur le coussin.
func _pose(m: Node3D, recipe: String) -> void:
	match recipe:
		"epee", "dague", "hache":
			m.rotation_degrees = Vector3(0, 0, 78)
			m.position = Vector3(0.22 if recipe != "hache" else 0.0, 0.05, 0)
		"bouclier":
			m.rotation_degrees = Vector3(-18, 0, 0)
			m.position.y = 0.30


func _process(_d: float) -> void:
	for p: Variant in _displays:
		if p:
			p.rotation.y = sin(Time.get_ticks_msec() * 0.0005) * 0.6
	var t := Time.get_ticks_msec() * 0.001
	fire = lerpf(fire, 1.0, 0.02)
	_fire_light.base = 3.0 * fire
	RenderingServer.global_shader_parameter_set("forge_feu", fire * (0.88 + 0.07 * sin(t * 9.0) + 0.06 * sin(t * 15.7) + 0.04 * sin(t * 29.0)))
