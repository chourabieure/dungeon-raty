extends Node
## Deux vrais jeux reliés par le réseau local de la machine. Lancé par tests/net.sh : un hôte, un invité, puis l'invité qui revient.
var G: Node
var N: Node
var S: Node
var main: Variant
var fails := 0
var role := ""

func ok(c: bool, what: String) -> void:
	print("  ok  " if c else "  KO  ", role, " : ", what)
	if not c: fails += 1

func until(f: Callable, sec := 12.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()

func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func ready_in(where: String) -> bool:
	return await until(func() -> bool: return main.scene and not main._busy and N.place() == where and N.players[N.me()].pret, 25.0)

## Étape franchie par l'un, attendue par l'autre.
func mark(k: String) -> void: S.ask("etape", {"k": k})
func reached(k: String, sec := 25.0) -> bool: return await until(func() -> bool: return S.read("etapes").has(k), sec)

func go(where: String) -> void:
	main._on_request("grotte" if where.begins_with("grotte") else "forge", {"stratum": where.get_slice(":", 1).to_int(), "alive": true})
	ok(await ready_in(where), "entre dans " + where)

func _ready() -> void:
	role = OS.get_cmdline_user_args()[1]
	var root := get_tree().root
	await get_tree().process_frame
	G = root.get_node("Game"); N = root.get_node("Net"); S = root.get_node("Shared")
	S.declare("etapes", {}, false)
	S.on("etape", func(_w: int, a: Dictionary) -> bool: S.patch("etapes", a.k, 1); return true)
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	await until(func() -> bool: return main.menus.size() == 1)
	if role == "hote": await host()
	else: await guest(role == "retour")
	print("ÉCHECS ", role, " : ", fails); get_tree().quit(1 if fails else 0)

func host() -> void:
	G.reset("Monde de test"); G.seed_base = 42; G.money = 500; G.stock = {"bronze": 10}
	main.leave_title(true); ok(await ready_in("forge"), "héberge depuis l'écran titre"); ok(N.mode == N.HOST, "port ouvert")
	ok(await until(func() -> bool: return N.here().size() == 1, 30.0), "l'invité arrive à la forge")
	var other: int = N.others()[0]
	var sync: Variant = main.scene.get_node("PlaceSync")
	ok(await until(func() -> bool: return sync.avatars.has(other) and sync.avatars[other].visible), "son gobelin est visible")
	ok(await reached("achat"), "l'invité a acheté"); ok(G.money == 488, "la caisse commune est débitée (%d)" % G.money)
	await go("grotte:0"); mark("hote_en_bas")
	ok(await until(func() -> bool: return N.here().size() == 1, 30.0), "l'invité descend aussi")
	var c: Variant = main.scene; var digs := func() -> int: return PlaceState.digs("grotte:0").size()
	ok(await reached("creuse"), "l'invité creuse"); ok(digs.call() >= 1, "le trou existe chez l'hôte"); ok(c.world._digs.size() > 0, "et dans sa roche")
	ok(await reached("filon"), "l'invité casse un filon"); ok(c._tracked.get("f0") == null or not is_instance_valid(c._tracked.f0), "le filon a disparu chez l'hôte")
	ok(await reached("rat_pret"), "l'invité est près d'un monstre")
	ok(await until(func() -> bool: return c.mob_sync.guard.values().has(other)), "l'invité garde des monstres : %s" % c.mob_sync.guard)
	ok(await reached("rat_mort"), "l'invité tue un monstre"); await wait(0.3)
	var n := int(PlaceState.new().get_script().get("KEY") == "lieux")
	ok(n == 1 and S.at("lieux", ["grotte:0", "morts"], {}).size() >= 1, "le mort est compté")
	# L'hôte frappe un monstre gardé par l'invité
	var mine: Variant = null
	for k: int in c.mob_sync.guard:
		if c.mob_sync.guard[k] == other and is_instance_valid(c.mob_sync.mobs.get(k)): mine = c.mob_sync.mobs[k]; break
	if mine:
		var num: int = mine.net_id
		mine.hurt(9999, c.player.global_position, 2.0); ok(await until(func() -> bool: return PlaceState.is_dead("grotte:0", num)), "coup à distance sur un monstre gardé par l'invité")
	else: print("  --  aucun monstre gardé par l'invité à ce moment")
	ok(await reached("fini", 30.0), "l'invité s'en va"); ok(await until(func() -> bool: return N.others().is_empty(), 15.0), "sa place est libre")
	ok(G.guests.size() == 2, "deux gobelins dans la sauvegarde"); var saved: Dictionary = G.guests.values().filter(func(p: Dictionary) -> bool: return p.nom == "Invite")[0].perso
	ok(saved.levels.pioche == 1 and saved.chest.get("ration", 0) == 1, "ses affaires sont gardées"); print("  --  sac gardé : ", saved.bag)
	ok(await until(func() -> bool: return N.others().size() == 1, 30.0), "il revient")
	ok(await reached("retour_ok", 30.0), "il a tout retrouvé"); var disk: Dictionary = Worlds.read(G.world_id); ok(disk.joueurs.size() == 2 and disk.monde.day == G.day, "fichier du monde écrit")
	N.leave(); await wait(0.5); ok(N.mode == N.OFF and N.place() == "grotte:0", "ferme la partie et continue seul")

func guest(back: bool) -> void:
	ok(N.join("127.0.0.1") == "", "appelle l'hôte"); ok(await ready_in("forge"), "entre dans le monde de l'hôte")
	if back:
		ok(G.levels.pioche == 1 and G.chest.get("ration", 0) == 1, "équipement et coffre retrouvés"); ok(G.world_name == "Monde de test", "monde de l'hôte")
		mark("retour_ok"); ok(await until(func() -> bool: return N.mode == N.OFF and not main.playing and main.menus.size() == 1, 20.0), "l'hôte ferme : retour au titre")
		ok(G.world_name != "Monde de test", "retrouve son propre monde"); return
	ok(G.money == 500 and G.stock.get("bronze") == 10, "voit la caisse et la réserve"); ok(G.pouch.get("ration") == 2, "a ses propres provisions")
	G.buy("ration"); await until(func() -> bool: return G.pouch.ration == 3); ok(G.pouch.ration == 3 and G.money == 488, "achète une ration avec la caisse commune")
	G.take(G.pouch, "ration"); G.give(G.chest, "ration"); G.levels["pioche"] = 1; mark("achat")
	ok(await reached("hote_en_bas"), "l'hôte descend"); await go("grotte:0")
	var c: Variant = main.scene; var p: Variant = c.player; var ore: Variant = c._tracked.get("f0"); var l: Variant = c.world.layout
	p.place(l.ground(ore.position + Vector3(ore.basis.y.x, 0, ore.basis.y.z).normalized() * 1.1) + Vector3.UP * 0.2, 0.0)
	await until(func() -> bool: return c.world.is_loaded(p.global_position) and p.is_on_floor())
	PlaceState.dig("grotte:0", p.global_position + Vector3.DOWN * 0.3, 0.7); ok(await until(func() -> bool: return c.world._digs.size() > 0), "son trou revient de l'hôte"); mark("creuse")
	for i in 14:
		if not is_instance_valid(ore): break
		p.face(ore._weak.global_position); p._attack_buf = 0.18; await wait(0.6)
	ok(not is_instance_valid(ore), "filon cassé"); mark("filon")
	ok(await until(func() -> bool: return G.bag_count() >= 2, 8.0), "minerai ramassé : %s" % G.bag)
	var foe: Variant = null; var far := 0.0
	for m in get_tree().get_nodes_in_group("monstre"):
		var d: float = m.global_position.distance_to(l.start)
		if m.data.ai == "ground" and d > far: foe = m; far = d
	p.place(foe.global_position + Vector3(1.2, 0.3, 0), 0.0); p.hp = 100.0
	ok(await until(func() -> bool: return foe.is_physics_processing() and c.mob_sync.guard.get(foe.net_id) == N.me()), "reçoit la garde du monstre le plus proche"); mark("rat_pret")
	await wait(1.5); foe.hurt(9999, p.global_position, 2.0); ok(await until(func() -> bool: return PlaceState.is_dead("grotte:0", foe.net_id)), "monstre vaincu"); mark("rat_mort")
	p._invuln = 99.0; await wait(3.0); p.hp = 100.0
	mark("fini"); await wait(0.5); main.back_to_title(); ok(await until(func() -> bool: return N.mode == N.OFF and main.menus.size() == 1), "quitte la partie")
