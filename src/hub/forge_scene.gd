class_name ForgeScene
extends Node3D
## L'atelier : une grotte qu'on agrandit à la pioche. Tout est redessiné d'après Game.chantier (voir Chantier), jamais d'après un clic.

const CELLAR := Vector3(-9.4, 0.05, 0.0)
const SPAWN := Vector3(-1.6, 0.05, 1.4)
const YAW := -PI * 0.5
## Vue de l'écran titre.
const TITLE := [Vector3(3.6, 0.25, 2.6), 0.98]

var player: Player
var env: Environment
var shop: Shop
var craft: ForgeGame
var rock: HubRock
var decor: HubDecor
var build: BuildMode
var fire := 1.0
## id de meuble -> Furniture
var furniture := {}
var _rank := 0


func _ready() -> void:
	if Game.chantier.is_empty():
		Game.chantier = Chantier.fresh()
		Game.shelf = Chantier.fresh_shelf()
	_environment()
	add_child(Fx.new())
	rock = HubRock.new()
	rock.scene = self
	add_child(rock)
	decor = HubDecor.new()
	decor.scene = self
	decor.rock = rock
	add_child(decor)
	shop = Shop.new()
	shop.scene = self
	add_child(shop)
	craft = ForgeGame.new()
	craft.scene = self
	add_child(craft)
	_rank = Chantier.rank(Game.chantier)
	refresh()
	_lights()
	player = Player.new()
	add_child(player)
	player.lamp.visible = false
	player.tool = Player.Tool.PICK
	player.place(SPAWN, YAW)
	build = BuildMode.new()
	build.scene = self
	add_child(build)
	_cave_mouth()
	Shared.changed.connect(_on_shared)
	Shared.replaced.connect(refresh)
	Sfx.loop("musique", "ambiance_forge", -13.0)


func _on_shared(k: String, _p: Array) -> void:
	if k == "chantier":
		refresh.call_deferred()
	elif k == "shelf":
		refresh_shelf.call_deferred()


# --- Dessin de l'état -------------------------------------------------------------------------------------------------

func refresh() -> void:
	var st: Dictionary = Game.chantier
	if not st.has("built"):
		return
	rock.refresh()
	decor.refresh()
	var seen := {}
	for b: Dictionary in st.built:
		seen[b.id] = true
		var old: Furniture = furniture.get(b.id)
		if old and old.data == b:
			continue
		if old:
			old.queue_free()
		var f := Furniture.make(b, self)
		add_child(f)
		furniture[b.id] = f
		if player:
			Fx.burst("poussiere", f.position + Vector3.UP * 0.2, Vector3.UP, Color(0.7, 0.64, 0.56))
			_step_aside(b)
	for id: int in furniture.keys():
		if not seen.has(id):
			furniture[id].queue_free()
			furniture.erase(id)
	var r := Chantier.rank(st)
	if r > _rank and player:
		Events.toast.emit("Nouveau rang : %s" % Db.RANGS[r].name, UiTheme.GOLD)
		Sfx.ui("fanfare", -3.0)
		get_tree().call_group("titreur", "headline", Db.RANGS[r].name, "De nouveaux plans et plus de visiteurs")
	_rank = r


## Un ami vient de bâtir là où l'on se tenait : on se retrouve devant le meuble, pas dedans.
func _step_aside(b: Dictionary) -> void:
	if Db.BUILDS[b.type].get("passe", false) or Chantier.cell_at(player.position) not in Chantier.cells(b.type, b.x, b.z, b.rot):
		return
	var to := Chantier.front(b.type, b.x, b.z, b.rot)
	if to:
		player.place(Chantier.pos(to[0]) + Vector3.UP * 0.05, player._yaw)


func refresh_shelf() -> void:
	for id: int in furniture:
		(furniture[id] as Furniture).refresh_shelf()


func of_type(type: String) -> Furniture:
	for id: int in furniture:
		if furniture[id].data.type == type:
			return furniture[id]
	return null


## Où se pose un client pour regarder la place `slot` : [point au sol, objet].
func slot_spot(slot: int) -> Array:
	var o := Chantier.slot_owner(Game.chantier, slot)
	if o.is_empty():
		return []
	var t := Transform3D(Basis(Vector3.UP, o[0].rot * PI * 0.5), Chantier.centre(o[0]))
	var p := Furniture.slot_pos(o[1])
	return [t * Vector3(p.x, 0, 1.25), t * p]


static func announce(got: Dictionary) -> void:
	var parts := []
	for k: String in got:
		parts.append("+%d %s" % [got[k], Db.item_name(k).to_lower()])
		Game.discover(k)
	if parts:
		Events.toast.emit(", ".join(parts), Color(0.95, 0.9, 0.75))
		Sfx.ui("ramasse", -7.0)


static func solid(m: Node3D, box: AABB) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(box.size.x, minf(box.size.y, 2.0), box.size.z) * Vector3(0.92, 1, 0.92)
	c.shape = s
	c.position = Vector3(box.get_center().x, box.position.y + s.size.y * 0.5, box.get_center().z)
	b.add_child(c)
	m.add_child(b)


# --- Décor fixe -------------------------------------------------------------------------------------------------------

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.085, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.44, 0.48)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.volumetric_fog_density = 0.014
	env.volumetric_fog_albedo = Color(0.86, 0.80, 0.68)
	env.volumetric_fog_length = 28.0
	env.volumetric_fog_anisotropy = 0.3
	env.fog_light_color = Color(0.40, 0.36, 0.32)
	env.fog_density = 0.012
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	Settings.tune(env)
	Events.settings_changed.connect(func() -> void: Settings.tune(env))
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _lights() -> void:
	# Une faille dans la voûte : le seul jour du camp de départ.
	var top := rock.march(Vector3(1.0, 2.5, -1.0), Vector3.UP)
	var s := SpotLight3D.new()
	s.light_color = Color(1.0, 0.96, 0.84)
	s.light_energy = 5.0
	s.light_volumetric_fog_energy = 4.0
	s.spot_range = 11.0
	s.spot_angle = 32.0
	s.spot_attenuation = 0.5
	add_child(s)
	s.look_at_from_position((top.pos if top else Vector3(1, 5.4, -1)) + Vector3.DOWN * 0.3, Vector3(0.2, 0, 0.6))
	LightBudget.register(s)
	var b := LightBudget.new()
	b.focus = func() -> Vector3: return player.head.global_position
	add_child(b)


func _cave_mouth() -> void:
	var p := Chantier.pos(Vector2i(-6, 0))
	Assets.node("grotte", "puits", self, p, PI * 0.5)
	Flicker.make(self, p + Vector3(0, 0.7, 0), Color(0.72, 0.86, 0.66), 1.1, 5.0, 2.0).set_meta("s", false)
	Interactable.make(self, p + Vector3.UP * 0.7, Vector3(2.0, 1.6, 1.8), "Descendre dans la grotte", func(pl: Player) -> void: Events.open_menu.emit("descente", {"player": pl}))


# --- Gestes -----------------------------------------------------------------------------------------------------------

func sleep_prompt() -> String:
	return "" if shop.opened else "Dormir jusqu'à demain"


func sleep(_p: Player) -> void:
	Shared.ask("fin_journee")
	Sfx.ui("soin", -4.0)
	Events.toast.emit("Jour %d. La grotte a bougé cette nuit." % Game.day, UiTheme.GOLD)


func _unhandled_input(e: InputEvent) -> void:
	if player == null or player.frozen or craft.active() or build.active():
		return
	if e.is_action_pressed("use_item"):
		get_viewport().set_input_as_handled()
		Events.open_menu.emit("chantier", {"scene": self, "player": player})


func _process(_d: float) -> void:
	fire = lerpf(fire, 1.0, 0.02)
	var f := of_type("forge")
	if f and f.fire:
		f.fire.base = 1.9 * fire
