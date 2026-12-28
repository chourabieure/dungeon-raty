extends RefCounted
## Vues de l'atelier, du camp de départ à la cité. Args : dossier [etape...] où etape = camp | mine | halle [+ clients]
const VIEWS := {
	"camp": {"vue": [Vector3(3.6, 0.05, 3.2), Vector3(-1.5, 0.9, -2.0)], "forge": [Vector3(0.4, 0.05, -1.0), Vector3(-3.4, 1.0, -5.5)], "comptoir": [Vector3(0.6, 0.05, 1.8), Vector3(4.6, 0.8, 2.6)], "puits": [Vector3(-6.5, 0.05, 0.4), Vector3(-12.0, 0.6, 0.0)], "route": [Vector3(6.0, 0.05, 2.0), Vector3(12.0, 1.0, 5.0)], "tente": [Vector3(-2.0, 0.05, -0.6), Vector3(-6.2, 0.6, 2.2)]},
	"halle": {"vue": [Vector3(5.4, 0.05, -1.4), Vector3(-2.0, 0.8, 0.4)], "clients": [Vector3(2.4, 0.05, 1.3), Vector3(6.0, 0.9, -0.8)], "marche": [Vector3(11.5, 0.05, -3.5), Vector3(15.0, 0.7, -7.5)], "ouest": [Vector3(-1.0, 0.05, 0.0), Vector3(7.0, 0.9, -1.0)], "galerie": [Vector3(0.0, 0.05, 5.0), Vector3(0.0, 1.0, 12.0)], "nord": [Vector3(6.0, 0.05, -14.0), Vector3(6.0, 1.2, -24.0)], "est": [Vector3(20.0, 0.05, 2.0), Vector3(27.0, 1.2, -2.0)], "porche": [Vector3(23.6, 0.05, -2.0), Vector3(30.0, 1.2, -2.0)], "quai": [Vector3(-8.0, 0.05, 19.0), Vector3(-12.5, 0.2, 22.5)]},
}


## Un atelier bien avancé, bâti avec les vraies règles.
static func grow(G: Node) -> void:
	var w := {"chantier": G.chantier, "stock": G.stock, "money": 99999, "shelf": G.shelf, "crafted": G.crafted}
	for k: String in Db.ITEMS:
		if Db.ITEMS[k].has("mat") or k == "champignon":
			w.stock[k] = 900
	var dig := func(x0: int, z0: int, x1: int, z1: int) -> void:
		for n in 40:
			for x in range(mini(x0, x1), maxi(x0, x1) + 1):
				for z in range(mini(z0, z1), maxi(z0, z1) + 1):
					Chantier.act(w, {"do": "dig", "x": x, "z": z, "pick": 5})
	dig.call(-3, 3, 4, 6)
	dig.call(-1, 7, 0, 10)
	dig.call(4, -4, 8, -1)
	dig.call(3, -9, 3, -4)
	var log_ := []
	for b: Array in [["scierie", -3, 4, 1], ["taille", -3, 6, 1], ["four_briques", 4, 4, 3], ["metier", 4, 6, 3], ["etabli", -1, -3, 0], ["perso", 3, 6, 2], ["etal", 6, -4, 0], ["etal", 8, -3, 3], ["tonneau", 5, -4, 0], ["pot_champi", 4, -4, 0], ["cuisine", 2, 6, 2], ["verrerie", 0, 6, 2], ["sertissage", 1, 3, 0], ["grande_enseigne", 4, -1, 0], ["vitrine", 8, -1, 3], ["vitrine", 7, -4, 0], ["banc", 5, -1, 2], ["table", 6, -2, 0], ["tapis", 1, 1, 0], ["statue", 1, -1, 0], ["lampadaire", 9, 3, 0], ["lampadaire", 3, -7, 0], ["lampadaire", 0, 9, 0], ["lampadaire", 8, 3, 0]]:
		var r: Dictionary = Chantier.act(w, {"do": "build", "type": b[0], "x": b[1], "z": b[2], "rot": b[3]})
		if not r.ok:
			log_.append("%s : %s" % [b, r.why])
	for t: String in ["forge", "forge", "comptoir"]:
		Chantier.act(w, {"do": "raise", "id": Chantier.first(w.chantier, t).id})
	for l: Dictionary in Chantier.routes(w.chantier):
		for c: Vector2i in l.path:
			Chantier.act(w, {"do": "pave", "x": c.x, "z": c.y, "lvl": {"est": 2, "nord": 3, "sud": 1}[l.id]})
	print("refusés : ", log_, " rang ", Chantier.rank(w.chantier), " points ", Chantier.points(w.chantier), " visiteurs ", Chantier.visitors(w.chantier))
	G._write_back(w)
	var goods := [["epee", "fer", 2], ["casque", "bronze", 3], ["marmite", "bronze", 1], ["hache", "argent", 1], ["dague", "mithril", 3], ["bouclier", "mithril", 4], ["epee", "orichalque", 4], ["casque", "argent", 2]]
	var shelf: Array = G.shelf.duplicate()
	for i in shelf.size():
		var g: Array = goods[i % goods.size()]
		shelf[i] = {"recipe": g[0], "metal": g[1], "quality": g[2], "price": 10}
		if i % 3 == 1:
			shelf[i].gem = ["rubis", "saphir", "emeraude"][i % 3]
	G.shelf = shelf


## Surfaces confondues : la caméra bouge d'un millimètre, une image propre ne change presque pas.
func flicker(tree: SceneTree, s: Variant, st: String, dir: String) -> void:
	var Sc: Variant = load("res://tests/shots/scintille.gd").new()
	s.player.hands.visible = false
	s.env.volumetric_fog_enabled = false
	s.env.glow_enabled = false
	for v: String in VIEWS[st]:
		s.player.place(VIEWS[st][v][0], 0.0)
		s.player.face(VIEWS[st][v][1])
		await tree.create_timer(0.4).timeout
		for f in s.find_children("*", "MeshInstance3D", true, false):
			if f.mesh is QuadMesh or f.mesh is PlaneMesh:
				f.visible = false
		var cam: Camera3D = tree.root.get_camera_3d()
		var fixed := Camera3D.new()
		s.add_child(fixed)
		fixed.global_transform = cam.global_transform
		fixed.fov = cam.fov
		fixed.near = cam.near
		fixed.far = cam.far
		fixed.current = true
		tree.paused = true
		RenderingServer.render_loop_enabled = true
		var A: Image = await Sc._shot(tree)
		fixed.global_position += Vector3(0.0006, 0.0006, 0.0006)
		var B: Image = await Sc._shot(tree)
		RenderingServer.render_loop_enabled = false
		tree.paused = false
		var d: Array = Sc._diff(A, B, 10)
		print("scintille ", st, " ", v, " ", d[0])
		if d[0] > 0.05:
			A.save_png("%s/sc_%s_%s_a.png" % [dir, st, v])
			B.save_png("%s/sc_%s_%s_b.png" % [dir, st, v])
		fixed.free()
		cam.current = true


## Ce qui s'enfonce dans la roche ou dans un voisin.
func clipping(s: Variant, st: String) -> void:
	var boxes := []
	for f: Node3D in s.furniture.values() + [s.decor._auto]:
		for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
			var b := m.mesh.get_aabb()
			if b.size.y < 0.3 or m.mesh is QuadMesh or m.mesh is BoxMesh:
				continue
			var deep := 0
			for x: float in [0.15, 0.5, 0.85]:
				for z: float in [0.15, 0.5, 0.85]:
					var q: Vector3 = m.global_transform * (b.position + b.size * Vector3(x, 0.55, z))
					deep += int(s.rock.sample(q) > 0.12)
			if deep > 2 and f is Furniture:
				print("dans la roche ", st, " : ", f.data.type, " ", m.global_position, " ", deep, "/9")
			var w := m.global_transform * b.grow(-0.06)
			for o: Array in boxes:
				if o[1] != f and o[0].intersects(w) and (f is Furniture) != (o[1] is Furniture):
					print("se touchent ", st, " : ", o[2], " / ", m.mesh.resource_name if m.mesh.resource_name else m.name, " ", m.global_position)
			boxes.append([w, f, f.data.type if f is Furniture else "vrac"])


## Le mode construction en action : un étal qu'on s'apprête à poser, puis une route qu'on trace.
func gesture(tree: SceneTree, G: Node, s: Variant, dir: String) -> void:
	G.stock = {"bois": 20, "fibre": 9, "pierre": 40}
	G.money = 80
	for shot: Array in [["bati", "batir", "etal", Vector3(2.4, 0.05, -1.6), Vector3(2.0, 0.0, 2.0)], ["route", "paver", 1, Vector3(5.6, 0.05, 1.0), Vector3(8.0, 0.0, 4.0)]]:
		s.player.place(shot[3], 0.0)
		s.player.face(shot[4])
		s.build.start(shot[1], shot[2])
		if shot[0] == "route":
			for x in [3, 4]:
				G.chantier_do({"do": "pave", "x": x, "z": 1, "lvl": 1})
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 700:
			await tree.process_frame
		RenderingServer.render_loop_enabled = true
		for i in 7:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/%s.png" % [dir, shot[0]])
		RenderingServer.render_loop_enabled = false
		s.build.stop()


func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var G: Node = tree.root.get_node("Game")
	G.reset()
	var stages: Array = a.slice(1).filter(func(x: String) -> bool: return VIEWS.has(x))
	for st: String in stages if stages else VIEWS.keys():
		if st == "halle":
			grow(G)
		var s: Variant = load("res://src/hub/forge_scene.gd").new()
		tree.root.add_child(s)
		var t0 := Time.get_ticks_msec()
		while s.rock.busy() or Time.get_ticks_msec() - t0 < 800:
			await tree.process_frame
		if "clients" in a:
			s.shop.open_shop()
			t0 = Time.get_ticks_msec()
			Engine.time_scale = 6.0
			while Time.get_ticks_msec() - t0 < 26000 and not s.shop._waiting():
				await tree.process_frame
			Engine.time_scale = 1.0
			print("clients ", s.shop.opened, " ", s.shop.customers.map(func(c: Variant) -> Array: return [c.state, c.position, c.slot]))
		if "scintille" in a:
			await flicker(tree, s, st, a[0])
			clipping(s, st)
		if "geste" in a:
			await gesture(tree, G, s, a[0])
		for v: String in VIEWS[st]:
			if a.any(func(x: String) -> bool: return x.begins_with("+")) and "+" + v not in a:
				continue
			RenderingServer.render_loop_enabled = false
			s.player.velocity = Vector3.ZERO
			s.player.place(VIEWS[st][v][0], 0.0)
			s.player.face(VIEWS[st][v][1])
			var t := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t < 500:
				await tree.process_frame
			RenderingServer.render_loop_enabled = true
			for i in 7:
				await tree.process_frame
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], st, v])
			print(st, " ", v, " pos ", s.player.global_position, " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		RenderingServer.render_loop_enabled = false
		s.queue_free()
		await tree.process_frame
