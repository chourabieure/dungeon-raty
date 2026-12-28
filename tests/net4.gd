extends Node
## Quatre joueurs sur une connexion lente (tests/lent.py), un cinquième refusé, une coupure brutale. Lancé par tests/net4.sh.
var G: Node
var N: Node
var S: Node
var main: Variant
var fails := 0
var role := ""

func ok(c: bool, what: String) -> void:
	print("  ok  " if c else "  KO  ", role, " : ", what)
	if not c: fails += 1

func until(f: Callable, sec := 20.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()

func wait(sec: float) -> void: await get_tree().create_timer(sec, true, false, true).timeout
func mark(k: String) -> void: S.ask("etape", {"k": k + "_" + role})
func all(k: String, n: int, sec := 25.0) -> bool:
	return await until(func() -> bool: return S.read("etapes").keys().filter(func(x: String) -> bool: return x.begins_with(k + "_")).size() >= n, sec)

func _ready() -> void:
	role = OS.get_cmdline_user_args()[1]
	var root := get_tree().root
	await get_tree().process_frame
	G = root.get_node("Game"); N = root.get_node("Net"); S = root.get_node("Shared")
	S.declare("etapes", {}, false)
	S.on("etape", func(_w: int, a: Dictionary) -> bool: S.patch("etapes", a.k, 1); return true)
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	await until(func() -> bool: return main.menus.size() == 1)
	var why := [""]
	N.ended.connect(func(r: String) -> void: why[0] = r)
	var hote := role == "hote"
	if hote:
		G.reset("Foule"); G.seed_base = 42; G.money = 12; main.leave_title(true)
	else:
		N.join("127.0.0.1:24690")
	if role == "e5":
		await until(func() -> bool: return why[0] != ""); ok("complète" in why[0], "cinquième refusé : " + why[0]); return finish()
	ok(await until(func() -> bool: return main.playing and not main._busy and N.place() == "forge"), "dans la forge")
	ok(await until(func() -> bool: return N.players.size() == 4), "quatre joueurs"); mark("la"); await all("la", 4)
	var before: int = G.pouch.ration; G.buy("ration"); await wait(1.0); mark("achat"); await all("achat", 4)
	if G.pouch.ration > before: mark("servi")
	await wait(1.0); ok(G.money == 0 and S.read("etapes").keys().filter(func(x: String) -> bool: return x.begins_with("servi_")).size() == 1, "un seul achat pour les 12 dernières pièces")
	main._on_request("grotte", {"stratum": 0}); ok(await until(func() -> bool: return main.scene is CaveScene and not main._busy and N.here().size() == 3, 30.0), "tous dans la grotte")
	var c: Variant = main.scene; var p: Variant = c.player; p._invuln = 9999.0; var l: Variant = c.world.layout; mark("bas"); await all("bas", 4)
	if hote:
		var items := []
		for i in 10: items.append(PlaceState.loot_at("bronze", p.global_position + Vector3.UP * 0.6, Vector3.UP * 0.2))
		PlaceState.drop("grotte:0", items)
	for i in 5: PlaceState.dig("grotte:0", l.start + Vector3(randf() * 4 - 2, 0.0, randf() * 4 - 2), 0.7); await wait(0.05)
	await until(func() -> bool: return S.at("lieux", ["grotte:0", "butin"], {}).is_empty(), 12.0); await wait(0.6)
	var mine: int = G.bag.get("bronze", 0); S.ask("etape", {"k": "sac_%s_%d" % [role, mine]}); await all("sac", 4)
	var total := 0
	for k: String in S.read("etapes"):
		if k.begins_with("sac_"): total += k.get_slice("_", 2).to_int()
	ok(total == 10, "dix minerais pour quatre, aucun en double (%d, dont %d pour moi)" % [total, mine])
	ok(await until(func() -> bool: return PlaceState.digs("grotte:0").size() == 20), "vingt trous"); S.ask("etape", {"k": "h_%s_%d" % [role, PlaceState.digs("grotte:0").hash()]}); await all("h", 4)
	var hs := {}
	for k: String in S.read("etapes"):
		if k.begins_with("h_"): hs[k.get_slice("_", 2)] = 1
	ok(hs.size() == 1, "la même grotte pour tous")
	# Tout le monde se disperse, puis e4 est coupé net
	var r: Dictionary = l.rooms[{"hote": 0, "e2": 3, "e3": 5, "e4": 7}[role]]; p.place(l.ground(r.floor) + Vector3.UP * 0.3, 0.0); await wait(2.0)
	if hote:
		var spread := {}
		for g: int in c.mob_sync.guard.values(): spread[g] = spread.get(g, 0) + 1
		ok(spread.size() >= 3, "monstres répartis : %s" % spread)
	var guards: Dictionary = c.mob_sync.guard.duplicate(); S.ask("etape", {"k": "g_%s_%d" % [role, guards.hash()]}); await wait(1.0); mark("epars")
	await all("epars", 4)
	if role == "e4": OS.kill(OS.get_process_id())
	var t := Time.get_ticks_msec(); ok(await until(func() -> bool: return N.players.size() == 3, 25.0), "joueur coupé retiré après %.0f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	await wait(1.0); ok(c.mob_sync.guard.values().all(func(g: int) -> bool: return N.players.has(g)), "ses monstres sont repris")
	# Fluidité : le monstre ou le gobelin d'un autre ne doit pas sauter
	mark("fin"); await all("fin", 3); await wait(0.5)
	if hote: await until(func() -> bool: return N.others().is_empty(), 10.0); ok(G.guests.size() == 4, "quatre gobelins sauvegardés")
	finish()

func finish() -> void:
	N.leave(); print("ÉCHECS ", role, " : ", fails); get_tree().quit(1 if fails else 0)
