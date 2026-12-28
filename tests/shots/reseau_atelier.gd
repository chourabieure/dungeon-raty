extends "res://tests/shots/reseau.gd"
## Deux gobelins dans le même atelier, boutique ouverte. Lancé par tests/reseau_captures.sh <dossier> atelier

func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var N: Node = tree.root.get_node("Net"); var G: Node = tree.root.get_node("Game"); var S: Node = tree.root.get_node("Shared")
	S.declare("etapes", {}, false)
	S.on("etape", func(_w: int, x: Dictionary) -> bool: S.patch("etapes", x.k, 1); return true)
	var m: Variant = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(m)
	await until(tree, func() -> bool: return not m.menus.is_empty())
	var hote: bool = a[1] == "hote"
	if hote:
		G.reset("La forge de Raty"); G.day = 12; G.deepest = 2
		load("res://tests/shots/atelier.gd").grow(G)
		G.money = 1840
		m.leave_title(true)
	else:
		N.join("127.0.0.1")
	await until(tree, func() -> bool: return m.scene and not m._busy and N.place() == "forge" and N.players[N.me()].pret and N.here().size() == 1, 90.0)
	var s: Variant = m.scene; var p: Variant = s.player
	p.place(Vector3(2.0, 0.05, -1.2) if hote else Vector3(6.2, 0.05, -1.6), 0.0)
	await until(tree, func() -> bool: return not s.rock.busy())
	S.ask("etape", {"k": a[1]})
	await until(tree, func() -> bool: return S.read("etapes").size() >= 2, 90.0)
	if hote:
		s.shop.open_shop()
	Engine.time_scale = 4.0
	await until(tree, func() -> bool: return s.shop.customers.size() >= 3 and s.shop._waiting() != null, 50.0)
	Engine.time_scale = 1.0
	var av: Variant = s.get_node("PlaceSync").avatars[N.others()[0]]
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 1200:
		p.face(av.global_position + Vector3.UP * 0.7)
		await tree.process_frame
	m.hud._title_t = 0.0
	await snap(tree, "%s/atelier_%s.png" % [a[0], a[1]])
	if hote:
		var b: Dictionary = Chantier.fresh()
		print("clients ", s.shop.customers.size(), " meubles ", s.furniture.size(), " camp ", b.built.size())
	S.ask("etape", {"k": a[1] + "2"})
	await until(tree, func() -> bool: return S.read("etapes").size() >= 4, 40.0)
