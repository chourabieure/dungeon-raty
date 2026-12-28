extends Node
## Règles de l'atelier, sans scène. godot --headless --path . -s tests/run.gd -- chantier
var fails := 0
func ok(c: bool, what: String) -> void:
	print("  ok  " if c else "  KO  ", what)
	if not c: fails += 1
func _ready() -> void:
	var w := {"chantier": Chantier.fresh(), "stock": {}, "money": 1000, "shelf": Chantier.fresh_shelf(), "crafted": []}
	var st: Dictionary = w.chantier
	ok(Chantier.PLAN.all(func(row: String) -> bool: return row.length() == 35) and Chantier.PLAN.size() == 27, "plan complet")
	for b: Dictionary in st.built:
		var skip: int = b.id
		ok(Chantier.can_place(st, b.type, b.x, b.z, b.rot, skip) == "", "départ : %s bien placé (%s)" % [b.type, Chantier.can_place(st, b.type, b.x, b.z, b.rot, skip)])
	var r: Array = Chantier.routes(st)
	ok(r[0].open and not r[1].open and not r[2].open, "seule la vieille route est ouverte (%d cases)" % r[0].path.size())
	print("  visiteurs ", Chantier.visitors(st), " rang ", Chantier.rank(st), " points ", Chantier.points(st), " charme ", Chantier.charm(st))
	ok(JSON.parse_string(JSON.stringify(st)) != null and Chantier.slots(st) == w.shelf.size(), "état JSON, vitrine cohérente")
	# Refus sans effet
	var h := w.hash()
	for a: Dictionary in [{"do": "dig", "x": 0, "z": 0}, {"do": "dig", "x": 9, "z": 9}, {"do": "build", "type": "etabli", "x": 0, "z": 0}, {"do": "build", "type": "zz"}, {"do": "remove", "id": 1}, {"do": "raise", "id": 1}, {"do": "pave", "x": 0, "z": 0, "lvl": 1}, {"do": "make", "poste": "scierie"}, {"do": "gem"}, {}]:
		var res: Dictionary = Chantier.act(w, a)
		ok(not res.ok and res.why != "" and w.hash() == h, "refus : %s -> %s" % [a.get("do", "vide"), res.why])
	# Creuser vers le nord jusqu'à l'escalier du col
	var n := 0
	for i in 400:
		var best: Variant = null
		var goal: Vector2i = Chantier.entry_cell("nord") + Vector2i(-1, 1)
		var from := Chantier.reach(st, Vector2i(0, -1), Chantier._solid(st))
		for c: Vector2i in from:
			for d in Chantier.VOISINS:
				if Chantier.can_dig(st, c + d, 5) == "" and (best == null or Vector2(c + d - goal).length() < Vector2(best - goal).length()): best = c + d
		if from.has(goal): break
		if not Chantier.act(w, {"do": "dig", "x": best.x, "z": best.y, "pick": 5}).ok: fails += 1
		n += 1
	r = Chantier.routes(st)
	ok(r[1].open, "le nord s'ouvre en %d cases, réserve %s" % [n, w.stock])
	# Paver
	w.stock["pierre"] = 500; var v0: float = r[0].flux
	for c: Vector2i in r[0].path: Chantier.act(w, {"do": "pave", "x": c.x, "z": c.y, "lvl": 1})
	r = Chantier.routes(st)
	ok(r[0].flux > v0, "gravier : le flux passe de %.1f à %.1f" % [v0, r[0].flux])
	# Bâtir, monter, démonter
	for k: String in ["bois", "fibre", "argile", "charbon", "brique", "planche", "dalle", "grand_os", "toile", "verre", "quartz", "resine"]: w.stock[k] = 200
	w.money = 9999
	var spots := []
	for z in range(-12, 13):
		for x in range(-16, 17): spots.append(Vector2i(x, z))
	var put := func(type: String) -> Dictionary:
		for c: Vector2i in spots:
			for rot in 4:
				if Chantier.can_place(st, type, c.x, c.y, rot) == "": return Chantier.act(w, {"do": "build", "type": type, "x": c.x, "z": c.y, "rot": rot})
		return {"ok": false, "why": "aucune place"}
	var e: Dictionary = put.call("etal")
	ok(e.ok and w.shelf.size() == 4, "second étal : 4 places")
	w.shelf[1] = {"recipe": "dague", "metal": "fer", "quality": 1, "price": 5}; w.shelf[3] = {"recipe": "epee", "metal": "fer", "quality": 1, "price": 9}
	var first := Chantier.first(st, "etal")
	ok(Chantier.act(w, {"do": "remove", "id": first.id}).ok and w.shelf.size() == 2 and w.shelf[1].recipe == "epee" and w.crafted.size() == 1 and not w.crafted[0].has("price"), "étal retiré : son objet revient, l'autre reste exposé")
	ok(Chantier.act(w, {"do": "raise", "id": Chantier.first(st, "forge").id}).ok and Chantier.first(st, "forge").lvl == 1, "forge niveau 2")
	ok(put.call("scierie").ok and Chantier.act(w, {"do": "make", "poste": "scierie", "r": 0, "n": 5}).got.planche == 15, "scierie : 15 planches")
	ok(put.call("taille").ok and put.call("four_briques").ok and put.call("metier").ok and put.call("etabli").ok, "postes de base")
	for i in 8: put.call("lampadaire")
	put.call("cuisine"); put.call("grande_enseigne")
	ok(Chantier.rank(st) >= 2, "rang atteint : %s (%.0f points)" % [Db.RANGS[Chantier.rank(st)].name, Chantier.points(st)])
	ok(put.call("sertissage").ok, "table de sertissage")
	w.stock["rubis"] = 1; var p0 := Db.fair_price(w.crafted[0])
	ok(Chantier.act(w, {"do": "gem", "it": w.crafted[0].duplicate(), "gem": "rubis"}).ok and Db.fair_price(w.crafted[0]) > p0, "rubis serti")
	# Ancienne sauvegarde
	var old := {"chantier": {}, "stock": {}, "money": 5, "shelf": [null, {"recipe": "epee", "metal": "fer", "quality": 1, "price": 9}, null, null, null, {"recipe": "epee", "metal": "fer", "quality": 2, "price": 9}], "crafted": []}
	Chantier.repair(old)
	ok(old.shelf.size() == 2 and old.shelf[1] != null and old.crafted.size() == 1, "ancienne vitrine à 6 places convertie")
	print("ÉCHECS : ", fails); get_tree().quit(1 if fails else 0)
