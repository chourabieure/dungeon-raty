class_name Pickup
extends Node3D
## Butin : jaillit, retombe, puis file vers le joueur. Trajectoire simulée à la main (pas de RigidBody).
## Au sol, il est à tout le monde : chacun le voit, l'hôte le donne au premier qui le touche.

const COLORS := {"viande_rat": Color(0.8, 0.35, 0.3), "aile_chauve": Color(0.45, 0.25, 0.4), "gelee": Color(0.4, 0.9, 0.5), "champignon": Color(0.3, 0.85, 0.75), "os": Color(0.9, 0.85, 0.7), "chair_zombie": Color(0.5, 0.6, 0.4)}

var id := ""
## Numéro du butin dans l'état du lieu.
var key := ""
var place := ""
var _v := Vector3.ZERO
var _t := 0.0
var _rest := false
var _refused := 0.0


## Fait jaillir un objet, pour tous les joueurs du lieu. `parent` : la scène du lieu.
static func drop(parent: Node, what: String, pos: Vector3, dir: Vector3) -> void:
	PlaceState.drop(parent.place if "place" in parent else Net.place(), [PlaceState.loot_at(what, pos, dir)])


## Appelé par PlaceSync quand l'hôte annonce un nouvel objet.
static func show_loot(parent: Node, where: String, n: String, it: Dictionary, moving: bool) -> Pickup:
	var p := Pickup.new()
	p.id = it.quoi
	p.key = n
	p.place = where
	parent.add_child(p)
	p.global_position = PlaceState.vec(it.p)
	p._v = PlaceState.vec(it.v) if moving else Vector3.ZERO
	return p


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
	elif Db.ITEMS.get(id, {}).has("gem"):
		m = Assets.node("gisements", "gemme", self)
		Assets.tint(m, Db.ITEMS[id].color)
		m.set_instance_shader_parameter("sheen", 0.4)
		m.scale = Vector3.ONE * 0.9
	elif Db.ITEMS.get(id, {}).has("mat") or id in ["sel", "truffe", "miel"]:
		m = Assets.node("gisements", id, self)
		m.scale = Vector3.ONE * (0.6 if id == "grand_os" else 0.85)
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


func _collect() -> void:
	if not Game.bag_room(id):
		Events.toast.emit("Sac plein !", Color(1, 0.55, 0.45))
		_refused = 3.0
		_v = Vector3(randf() - 0.5, 1.5, randf() - 0.5)
		return
	# Le nœud disparaît quand l'hôte l'annonce. S'il ne répond pas, on réessaiera.
	_refused = 1.0
	Shared.ask("ramasser", {"lieu": place, "n": key}, _got)


static func _got(what: Variant) -> void:
	if what == null:
		return
	if what == "or":
		Sfx.ui("piece", -12.0)
	elif Game.bag_add(what):
		Events.toast.emit("+1 %s" % Db.item_name(what), Db.METALS[what].color.lerp(Color.WHITE, 0.3) if Db.METALS.has(what) else Color(0.9, 0.85, 0.7))
		Sfx.ui("ramasse", -9.0)
	else:
		# Deux objets demandés pour une seule place : celui-ci retourne par terre.
		var pl: Player = (Engine.get_main_loop() as SceneTree).get_first_node_in_group("joueur")
		if pl:
			PlaceState.drop(Net.place(), [PlaceState.loot_at(what, pl.global_position + Vector3.UP, pl.look_dir())])
