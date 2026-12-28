class_name AtelierMenus
extends RefCounted
## Écrans de l'atelier : plans à bâtir, transformations, cuisine, sertissage. Même format de données que Menus.

const OUTILS := [
	["deplacer", "Déplacer un meuble", "Vise un meuble, prends-le, repose-le ailleurs. Rien n'est perdu, pas même ce qu'il expose."],
	["monter", "Améliorer un meuble", "La forge et le comptoir ont de meilleures versions. Vise, paie, admire."],
	["demonter", "Démonter un meuble", "Rend la moitié des matériaux. L'autre moitié devient des échardes."],
]


static func open(id: String, m: BookMenu, a: Dictionary) -> void:
	match id:
		"chantier":
			m.tabs = [{"text": "Chantier", "icon": "plan_comptoir"}, {"text": "Atelier", "icon": "plan_forge"}, {"text": "Boutique", "icon": "plan_etal"}, {"text": "Confort", "icon": "plan_feu"}, {"text": "Routes", "icon": "plan_route_2"}]
			m.tab = a.get("tab", 0)
			m.build = _chantier.bind(a)
		"poste": m.build = _poste.bind(a)
		"cuisine": m.build = _cuisine
		"sertir":
			for g: String in ["emeraude", "saphir", "rubis", "diamant"]:
				m.tabs.append({"text": Db.ITEMS[g].name, "icon": g, "known": Game.stock.get(g, 0) > 0, "n": Game.stock.get(g, 0), "color": Db.ITEMS[g].color.lerp(Color(0.62, 0.45, 0.33), 0.3)})
			m.build = _sertir


static func _needs(cost: Dictionary) -> Array:
	var out := []
	for k: String in cost:
		out.append({"icon": "piece" if k == "or" else k, "have": Game.money if k == "or" else Game.stock.get(k, 0), "need": cost[k]})
	return out


static func _build(a: Dictionary, tool: String, id: Variant = null) -> Callable:
	return func() -> String:
		var mode: BuildMode = a.scene.build
		mode.start.call_deferred(tool, id)
		return "close"


# --- Chantier ---------------------------------------------------------------------------------------------------------

static func _chantier(t: int, a: Dictionary) -> Dictionary:
	match t:
		0: return _overview(a)
		4: return _roads(a)
	return _plans(Db.CATS[t - 1], a)


static func _overview(a: Dictionary) -> Dictionary:
	var st: Dictionary = Game.chantier
	var r := Chantier.rank(st)
	var p := Chantier.points(st)
	var top := r + 1 >= Db.RANGS.size()
	var lines := Chantier.routes(st)
	var busy: bool = a.scene.shop.opened
	var rows := []
	for o: Array in OUTILS:
		rows.append({"text": o[1], "off": busy, "act": _build(a, o[0]), "fiche": {"art": "raty", "art_size": 170.0, "title": o[1], "note": o[2], "verb": "Choisir le meuble", "why": "Pas pendant l'ouverture"}})
	for l: Dictionary in lines:
		var e: Dictionary = Db.ENTREES[l.id]
		var f := {"art": "plan_route_2", "art_size": 150.0, "title": e.name, "kicker": "Route ouverte" if l.open else "Encore bouchée", "note": e.blurb}
		if l.open:
			f.stats = [{"icon": "sac", "label": "Longueur", "value": "%d m" % (l.path.size() * 2)}, {"icon": "pierre", "label": "État du sol", "value": "%d %%" % roundi(l.sol * 100)}, {"icon": "lanterne", "label": "Éclairée", "value": "%d %%" % roundi(l.lumiere * 100)}, {"icon": "piece", "label": "Aventuriers par jour", "value": "%.1f" % l.flux, "color": UiTheme.MOSS}]
		else:
			f.note += " Creuse %s jusqu'à la lumière du jour." % {"est": "vers l'est", "nord": "vers le nord", "sud": "vers le sud"}[l.id]
		rows.append({"text": e.name, "right": "%.1f par jour" % l.flux if l.open else "à percer", "fiche": f})
	return {"title": Db.RANGS[r].name, "count": "%d / %d" % [int(p), Db.RANGS[r + 1].pts] if not top else "Rang ultime", "subtitle": "%d visiteurs attendus. Prochain rang : %s." % [Chantier.visitors(st, lines), Db.RANGS[r + 1].name.to_lower() if not top else "aucun, repose-toi"], "rows": rows, "row_h": 66.0, "tabs_hint": "Plans"}


static func _plans(cat: String, a: Dictionary) -> Dictionary:
	var w := BuildMode.world()
	var st: Dictionary = Game.chantier
	var rows := []
	for id: String in Db.BUILDS:
		var d: Dictionary = Db.BUILDS[id]
		if d.cat != cat:
			continue
		var n := Chantier.count(st, id)
		var why := Chantier.can_afford(w, id)
		var known: bool = Chantier.rank(st) >= d.get("rang", 0)
		var stats := []
		if d.get("charme", 0):
			stats.append({"icon": "coeur", "label": "Charme", "value": "+%d" % d.charme, "color": UiTheme.MOSS})
		if d.get("patience", 0):
			stats.append({"icon": "eclair", "label": "Patience des clients", "value": "+%d s" % d.patience, "color": UiTheme.MOSS})
		if d.max < 20:
			stats.append({"icon": "plan_" + id, "label": "Déjà bâti", "value": "%d sur %d" % [n, d.max]})
		var f := {"title": d.name, "kicker": d.effets[0], "note": d.blurb, "art_size": 176.0, "stats": stats, "needs": _needs(d.cout[0]), "needs_title": "Matériaux", "verb": "Bâtir", "why": why, "unknown": d.name, "hint": "Un plan du rang « %s ». Creuse, bâtis, trace des routes." % Db.RANGS[d.get("rang", 0)].name}
		if n >= d.max:
			f.erase("needs")
		rows.append({"text": d.name, "icon": "plan_" + id, "n": n, "known": known, "off": why != "" or a.scene.shop.opened, "fiche": f, "act": _build(a, "batir", id)})
	return {"title": cat, "count": Db.RANGS[Chantier.rank(st)].name, "subtitle": "Choisis un plan, puis pose-le où tu veux.", "layout": "grille", "cols": 4, "lines": 4, "cell": 138.0, "rows": rows, "tabs_hint": "Plans"}


static func _roads(a: Dictionary) -> Dictionary:
	var w := BuildMode.world()
	var rows := []
	for i in range(1, Db.ROUTES.size()):
		var d: Dictionary = Db.ROUTES[i]
		var locked: bool = Chantier.rank(Game.chantier) < d.rang
		var m := Chantier.missing(w, d.cout)
		rows.append({"text": d.name, "icon": "plan_route_%d" % i, "known": not locked, "off": locked or not m.is_empty(), "act": _build(a, "paver", i), "fiche": {"title": d.name, "kicker": "Prix pour une case", "note": d.blurb, "stats": [{"icon": "eclair", "label": "On y marche", "value": "%d %% plus vite" % roundi((d.vitesse - 1.0) * 100), "color": UiTheme.MOSS}], "needs": _needs(d.cout), "needs_title": "Matériaux", "verb": "Tracer", "why": "Rang requis : %s" % Db.RANGS[d.rang].name if locked else Chantier.why_missing(m), "unknown": d.name, "hint": "Un plan du rang « %s »." % Db.RANGS[d.rang].name}})
	return {"title": "Routes", "count": "%d cases" % Game.chantier.floors.size(), "subtitle": "Un bon sol et des lanternes : les aventuriers viennent plus nombreux, et plus vite.", "layout": "grille", "cols": 3, "foot": 50.0, "rows": rows, "tabs_hint": "Plans"}


# --- Postes -----------------------------------------------------------------------------------------------------------

static func _poste(_t: int, a: Dictionary) -> Dictionary:
	var id: String = a.poste
	var rows := []
	for i in Db.POSTES[id].size():
		var r: Dictionary = Db.POSTES[id][i]
		var most := 99
		for k: String in r.de:
			most = mini(most, Game.stock.get(k, 0) / int(r.de[k]))
		for n: int in [1, maxi(2, most)]:
			var cost := {}
			for k: String in r.de:
				cost[k] = r.de[k] * n
			var f := {"title": "%d × %s" % [r.n * n, Db.item_name(r.vers).to_lower()], "kicker": "En réserve : %d" % Game.stock.get(r.vers, 0), "note": Db.ITEMS[r.vers].blurb, "needs": _needs(cost), "needs_title": "Il faut", "verb": "Fabriquer", "why": "Il manque de quoi faire"}
			rows.append({"text": "%s : %s" % [Db.item_name(r.de.keys()[0]), "une fournée" if n == 1 else "tout"], "icon": r.vers, "right": "%d" % (r.n * n), "off": most < n, "fiche": f, "act": func() -> void:
				Game.chantier_do({"do": "make", "poste": id, "r": i, "n": n}, func(res: Variant) -> void:
					if res is Dictionary and res.get("ok", false):
						Sfx.ui({"scierie": "impact", "taille": "roche", "metier": "page"}.get(id, "souffle"), -4.0)
						ForgeScene.announce(res.got))})
	return {"title": Db.BUILDS[id].name, "subtitle": Db.BUILDS[id].blurb, "rows": rows, "row_h": 82.0, "money": false}


static func _cuisine(_t: int) -> Dictionary:
	var rows := []
	for c: Dictionary in Db.COOKING:
		var out: Dictionary = Db.ITEMS[c.out]
		var f: Dictionary = Menus._dish_fiche(c, Game.stock)
		f.hint = "Réunis les ingrédients dans la réserve."
		f.verb = "Cuisiner"
		f.why = "Il manque des ingrédients"
		rows.append({"text": out.name, "icon": c.out, "known": f.ready or Game.codex.has(c.out), "off": not f.ready, "fiche": f, "act": func() -> void:
			Game.pay(c.needs, func(ok: Variant) -> void:
				if ok:
					Game.give(Game.pouch, c.out)
					Sfx.ui("mange", -4.0)
					Events.toast.emit("%s : dans la besace" % out.name, UiTheme.GOOD))})
	return {"title": "Cuisine", "subtitle": "Tout vient de la réserve, tout part dans la besace.", "layout": "grille", "cols": 4, "cell": 138.0, "rows": rows, "money": false}


static func _sertir(t: int) -> Dictionary:
	var gem: String = ["emeraude", "saphir", "rubis", "diamant"][t]
	var g: Dictionary = Db.ITEMS[gem]
	var rows := []
	for it: Dictionary in Game.crafted:
		if it.get("gem", ""):
			continue
		var f: Dictionary = Menus.craft_fiche(it.recipe, it.metal, it.quality)
		var after := it.duplicate()
		after.gem = gem
		f.stats = [{"icon": "piece", "label": "Prix estimé", "value": "%s  ›  %s or" % [UiTheme.num(Db.fair_price(it)), UiTheme.num(Db.fair_price(after))], "color": UiTheme.MOSS}]
		f.needs = _needs({gem: 1})
		f.verb = "Sertir"
		f.why = "Pas de %s en réserve" % g.name.to_lower()
		rows.append({"text": Db.craft_name(it), "icon": Menus.craft_icon(it.recipe, it.metal), "medal": it.quality, "off": Game.stock.get(gem, 0) < 1, "fiche": f, "act": func() -> void:
			Game.chantier_do({"do": "gem", "it": it, "gem": gem}, func(res: Variant) -> void:
				if res is Dictionary and res.get("ok", false):
					Sfx.ui("parfait", -4.0)
					Events.toast.emit("%s, avec %s" % [Db.craft_name(it), g.name.to_lower()], g.color.lerp(Color.WHITE, 0.4)))})
	return {"title": g.name, "count": "%d en réserve" % Game.stock.get(gem, 0), "subtitle": g.blurb, "layout": "grille", "cols": 4, "lines": 3, "cell": 140.0, "rows": rows, "money": false, "tabs_hint": "Gemme", "empty": "Rien à sertir.\nForge d'abord quelque chose qui le mérite.", "fiche": {"art": gem, "title": g.name, "note": "Multiplie le prix par %s." % str(g.gem).replace(".", ",")} if rows.is_empty() else {}}
