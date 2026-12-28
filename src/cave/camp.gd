class_name Camp
extends Node3D
## Camp de survie : un fagot l'allume, puis on cuisine et on se repose une fois par feu.

var lit := false
var place := ""
var rested := false
var _light: Flicker


func _ready() -> void:
	Assets.node("grotte", "foyer", self)
	Assets.node("grotte", "chaudron", self)
	Assets.node("grotte", "couchage", self, Vector3(1.7, 0.02, 0.5), 0.6)
	Assets.node("grotte", "couchage", self, Vector3(-1.2, 0.02, 1.5), -0.8)
	Interactable.make(self, Vector3(0, 0.5, 0), Vector3(1.1, 1.1, 1.1), _prompt, _use)


func _prompt() -> String:
	if lit:
		return "Cuisiner et se reposer"
	return "Allumer le camp (1 fagot)" if Game.pouch.get("fagot", 0) > 0 else "Camp éteint : il te faut un fagot"


func _use(p: Player) -> void:
	if not lit:
		if Game.take(Game.pouch, "fagot"):
			PlaceState.do_once(place, "camp")
			Events.toast.emit("Le feu prend. Les monstres gardent leurs distances.", Color(1, 0.8, 0.5))
		return
	Events.open_menu.emit("camp", {"camp": self, "player": p})


func light_up() -> void:
	if lit:
		return
	lit = true
	_light = Flicker.make(self, Vector3(0, 0.75, 0), Color(1.0, 0.76, 0.50), 2.0, 8.5, 1.0)
	var f := flames(0.30)
	f.position.y = 0.06
	add_child(f)
	Sfx.at("feu", global_position, 0.0)
	add_to_group("feu")


## Flamme dessinée (camp, torches, fourneau) : un quad, un shader, aucune particule.
static func flames(size: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 2.4)
	q.center_offset = Vector3(0, 1.0, 0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flamme.gdshader")
	mat.set_shader_parameter("graine", randf() * 50.0)
	q.material = mat
	m.mesh = q
	m.scale = Vector3.ONE * size
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 1.0
	m.visibility_range_end = 30.0
	return m
