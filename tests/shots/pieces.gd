extends RefCounted
## Pièces 3D sur fond transparent, source des vignettes du carnet (tools/illustrations.py). Args : dossier [noms séparés par des virgules]
## Une ligne : kit, pièce ou créature, lacet, tangage, roulis, teinte.
const TAILLE := 640
const OBJETS := {
	"marmite": ["forge", -25, 18, 0], "dague": ["forge", 0, 0, -45], "epee": ["forge", 0, 0, -45], "hache": ["forge", 0, 0, -38],
	"bouclier": ["forge", -22, 6, -8], "casque": ["forge", 28, 12, 0], "lingot": ["forge", 35, 28, 0], "enclume": ["forge", 30, 16, 0],
	"pioche": ["gobelin", 0, 0, -40], "arme": ["gobelin", 0, 0, -40], "lanterne": ["gobelin", 25, 10, 0], "bombe": ["gobelin", 25, 12, 0],
	"potion": ["gobelin", 25, 10, 0], "ration": ["gobelin", 30, 28, 0], "marteau": ["gobelin", 0, 0, -40],
	"pepite": ["grotte", 30, 20, 0], "pepites": ["grotte", 30, 25, 0], "champi_a": ["grotte", 20, 12, 0], "champi_b": ["grotte", 20, 12, 0], "os": ["grotte", 30, 40, 0],
	"corde": ["grotte", 30, 20, 0], "couchage": ["grotte", 35, 25, 0], "chaudron": ["grotte", 30, 20, 0], "foyer": ["grotte", 30, 25, 0], "crane": ["grotte", 160, 8, 0], "cristal": ["grotte", 20, 12, 0],
}
const BETES := {"rat": [205, 14], "chauve_souris": [195, 4], "slime": [200, 12], "squelette": [205, 6], "zombie": [205, 6]}


func run(tree: SceneTree, a: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(TAILLE, TAILLE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.62, 0.55, 0.58)
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.light_energy = 1.5
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 0, 10)
	vp.add_child(cam)
	cam.current = true
	var want: PackedStringArray = a[1].split(",") if a.size() > 1 else PackedStringArray()
	for n: String in OBJETS.keys() + BETES.keys():
		if not want.is_empty() and n not in want:
			continue
		var pivot := Node3D.new()
		vp.add_child(pivot)
		if BETES.has(n):
			var m: Variant = load("res://src/mobs/mob.gd").create(n, 0, null)
			pivot.add_child(m)
			m.rig.visible = true
			m.yaw = 0.0
			m.rig._phase = 0.9
			m.rig._process(0.001)
			m.rig.rotation = Vector3.ZERO
			if n == "chauve_souris":
				m.rig._rot("aile_d", 0, 0, 0.35)
				m.rig._rot("aile_g", 0, 0, -0.35)
			pivot.rotation_degrees = Vector3(BETES[n][1], BETES[n][0], 0)
		else:
			var d: Array = OBJETS[n]
			var o: Variant = load("res://src/core/assets.gd").node(d[0], n, pivot)
			o.rotation_degrees.y = d[1]
			pivot.rotation_degrees = Vector3(d[2], 0, d[3])
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in pivot.find_children("*", "MeshInstance3D", true, false):
			var b := mi.global_transform * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		pivot.position -= box.get_center()
		cam.size = maxf(box.size.x, box.size.y) * 1.12
		for i in 4:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [a[0], n])
		pivot.free()
