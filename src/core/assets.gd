class_name Assets
extends RefCounted
## Accès aux kits Blender : assets/models/<kit>.glb (un objet nommé par pièce) + atlas assets/textures/kit_<kit>_*.webp.
## Un seul matériau par kit. Une pièce manquante donne un cube : le jeu tourne toujours, même sans modèle.

static var _kits := {}
static var _mats := {}


static func material(kit: String, variant := "kit") -> ShaderMaterial:
	var key := kit + variant
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % variant)
		for t: String in ["a", "orm", "e"]:
			var path := "res://assets/textures/kit_%s_%s.webp" % [kit, t]
			if ResourceLoader.exists(path):
				m.set_shader_parameter("tex_" + t, load(path))
		# Contour encré plus épais sur ce qui vit et ce qu'on tient, comme un personnage posé sur un décor peint.
		if kit in ["monstres", "raty"] or variant == "kit_main":
			var ink := ShaderMaterial.new()
			ink.shader = load("res://shaders/%s.gdshader" % ("contour_main" if variant == "kit_main" else "contour"))
			m.next_pass = ink
		_mats[key] = m
	return _mats[key]


static func _kit(kit: String) -> Dictionary:
	if not _kits.has(kit):
		var out := {}
		var path := "res://assets/models/%s.glb" % kit
		if ResourceLoader.exists(path):
			var root: Node = (load(path) as PackedScene).instantiate()
			for n in root.find_children("*", "MeshInstance3D", true, false):
				var m: Mesh = (n as MeshInstance3D).mesh
				m.surface_set_material(0, material(kit))
				out[String(n.name)] = m
			root.free()
		_kits[kit] = out
	return _kits[kit]


static func has(kit: String, part: String) -> bool:
	return _kit(kit).has(part)


static func mesh(kit: String, part: String) -> Mesh:
	var k := _kit(kit)
	if not k.has(part):
		push_warning("Modèle manquant : %s/%s" % [kit, part])
		var b := BoxMesh.new()
		b.size = Vector3.ONE * 0.3
		k[part] = b
	return k[part]


static func node(kit: String, part: String, parent: Node = null, pos := Vector3.ZERO, yaw := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = part
	m.mesh = mesh(kit, part)
	m.position = pos
	m.rotation.y = yaw
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if parent:
		parent.add_child(m)
	return m


## Objet forgé aux couleurs de son métal.
static func craft(it: Dictionary, parent: Node = null) -> MeshInstance3D:
	var m := node("forge", it.recipe, parent)
	tint(m, Db.METALS[it.metal].color)
	return m


static func tint(m: GeometryInstance3D, c: Color) -> void:
	m.set_instance_shader_parameter("tint", Color(c.r, c.g, c.b, 1.0))
