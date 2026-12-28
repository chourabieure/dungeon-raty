class_name Camp
extends Node3D
## Camp de survie : un fagot l'allume, puis on cuisine et on se repose une fois par feu.

var lit := false
var rested := false
var _flames: GPUParticles3D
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
			light_up()
			Events.toast.emit("Le feu prend. Les monstres gardent leurs distances.", Color(1, 0.8, 0.5))
		return
	Events.open_menu.emit("camp", {"camp": self, "player": p})


func light_up() -> void:
	lit = true
	_light = Flicker.make(self, Vector3(0, 0.75, 0), Color(1.0, 0.55, 0.22), 3.4, 9.0, 1.8)
	add_child(flames(0.24))
	Sfx.at("feu", global_position, 0.0)
	add_to_group("feu")


## Flammes GPU réutilisables (camp, torches, fourneau).
static func flames(size: float, amount := 22) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.75
	p.preprocess = 1.0
	p.position.y = size * 0.6
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 24.0
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = size * 0.5
	m.direction = Vector3.UP
	m.spread = 12
	m.initial_velocity_min = size * 2.0
	m.initial_velocity_max = size * 4.5
	m.gravity = Vector3(0, size * 3.0, 0)
	m.scale_min = 0.5
	m.scale_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(0.25, 1))
	c.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.78, 0.30, 0.9))
	g.add_point(0.5, Color(1.0, 0.32, 0.06, 0.7))
	g.set_color(1, Color(0.5, 0.06, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size * 1.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.6, 1.4, 1.2)
	mat.albedo_texture = Fx._blob()
	q.material = mat
	p.draw_pass_1 = q
	return p
