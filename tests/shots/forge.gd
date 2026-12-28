extends RefCounted
## Vues de la maison. Args : dossier [noms...]
const VIEWS := {
	"forge": [Vector3(-0.3, 0.05, 1.2), Vector3(-3.4, 0.9, -2.2)],
	"boutique": [Vector3(0.6, 0.05, 1.7), Vector3(4.6, 0.9, -1.2)],
	"cave": [Vector3(-3.6, -2.75, 1.9), Vector3(-3.0, -1.6, -4.0)],
}
func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var G: Node = tree.root.get_node("Game")
	G.shelf = [{"recipe": "epee", "metal": "fer", "quality": 2, "price": 120}, {"recipe": "casque", "metal": "bronze", "quality": 3, "price": 95}, {"recipe": "marmite", "metal": "bronze", "quality": 1, "price": 40}, {"recipe": "hache", "metal": "argent", "quality": 1, "price": 400}, null, {"recipe": "bouclier", "metal": "mithril", "quality": 4, "price": 1400}]
	var s: Variant = load("res://src/hub/forge_scene.gd").new()
	tree.root.add_child(s)
	for i in 5:
		await tree.process_frame
	if a.size() > 1 and "clients" in a:
		s.shop.open_shop()
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 9000:
			await tree.process_frame
	for v: String in VIEWS:
		if a.size() > 1 and v not in a:
			continue
		RenderingServer.render_loop_enabled = false
		s.player.velocity = Vector3.ZERO
		s.player.place(VIEWS[v][0], 0.0)
		s.player.face(VIEWS[v][1])
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 500:
			await tree.process_frame
		RenderingServer.render_loop_enabled = true
		for i in 7:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/%s.png" % [a[0], v])
		print(v, " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
