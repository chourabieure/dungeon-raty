class_name Menus
extends RefCounted
## Contenu de tous les menus. Chaque fonction décrit des lignes et des fiches ; aucune logique d'affichage ici.

## Libellé et format de la valeur montrée à l'établi.
const STAT_LABELS := {"pioche": ["Puissance de minage", "%d"], "arme": ["Dégâts", "%d"], "armure": ["Points de vie", "%d"], "sac": ["Places de minerai", "%d"], "lanterne": ["Portée de la lumière", "%d m"], "bottes": ["Endurance", "%d"]}


## Métal le plus rare que fond chaque niveau de forge.
const FONTE := [2, 4, 5]


static func open(id: String, a: Dictionary) -> ListMenu:
	if id == "titre":
		var tm := TitleMenu.new()
		tm.build = _title.bind(a)
		tm.closable = false
		return tm
	var m := BookMenu.new()
	match id:
		"marchand": m.build = _merchant
		"ameliorations": m.build = _upgrades
		"recettes":
			for k: String in Db.METAL_ORDER:
				m.tabs.append({"text": Db.METALS[k].name, "icon": k, "known": Game.stock.get(k, 0) > 0, "n": Game.stock.get(k, 0), "color": Db.METALS[k].color.lerp(Color(0.62, 0.45, 0.33), 0.25)})
			m.tab = Db.METAL_ORDER.find(_first_metal())
			m.build = _recipes.bind(a)
		"vitrine": m.build = _shelf.bind(a)
		"camp": m.build = _camp.bind(a)
		"descente": m.build = _dive
		"sac":
			m.tabs = [{"text": "Réserve", "icon": "sac"}, {"text": "Œuvres", "icon": "epee_fer"}, {"text": "Bestiaire", "icon": "rat"}, {"text": "Cuisine", "icon": "ragout"}]
			m.toggle = "bag"
			m.build = _notebook
		"pause": m.build = _pause.bind(a)
		"reglages": m.build = _settings
		"coffre":
			m.tabs = [{"text": "Reprendre", "icon": "sac"}, {"text": "Déposer", "icon": "ration"}]
			m.build = _chest
		"plusieurs":
			Net.listen(true)
			m.closed.connect(func() -> void: Net.listen(false))
			m.build = _together.bind(m)
		"mondes": m.build = _worlds.bind(a)
		"inviter": m.build = _invite
		"attente":
			m.closable = false
			m.build = _waiting.bind(m)
		_: AtelierMenus.open(id, m, a)
	return m


# --- Fiches communes --------------------------------------------------------------------------------------------------

static func item_fiche(id: String) -> Dictionary:
	if Db.METALS.has(id):
		var m: Dictionary = Db.METALS[id]
		var where := []
		for i in Db.STRATA.size():
			if Db.STRATA[i].ores.has(id):
				where.append(Db.STRATA[i].name if i <= Game.deepest else "plus bas…")
		return {"title": m.name, "kicker": "Minerai, rareté %d sur %d" % [m.tier, Db.METAL_ORDER.size()], "note": "Se trouve ici : %s." % ", ".join(where),
			"stats": [{"icon": "piece", "label": "Valeur à l'unité", "value": "%d or" % m.value}, {"icon": "pioche", "label": "Dureté du filon", "value": m.hp}, {"icon": "eclair", "label": "Chaleur de fonte", "value": "%d %%" % roundi(m.melt * 100)}]}
	var it: Dictionary = Db.ITEMS[id]
	var kind: String = "Provision" if it.get("shop", false) else ("Plat cuisiné" if it.has("heal") else ("Gemme" if it.has("gem") else (["", "Matériau brut", "Matériau travaillé"][it.mat] if it.has("mat") else "Ingrédient")))
	var f := {"title": it.name, "kicker": kind, "note": it.blurb, "stats": _item_stats(it)}
	if it.has("gem"):
		f.stats = [{"icon": "piece", "label": "Sertie, multiplie le prix par", "value": str(it.gem).replace(".", ",")}]
	if it.has("mat"):
		f.strip = {"title": "Sert à bâtir", "items": _builds_with(id)}
	if kind == "Ingrédient":
		var dishes := _dishes_with(id)
		if dishes:
			f.strip = {"title": "Sert à cuisiner", "items": dishes}
	return f


static func _item_stats(it: Dictionary) -> Array:
	var s := []
	if it.has("heal"):
		s.append({"icon": "coeur", "label": "Rend", "value": "%d PV" % it.heal, "color": UiTheme.MOSS})
	if it.has("buff"):
		s.append({"icon": "eclair", "label": "Effet, %d s" % it.buff[1], "value": _upper(Db.BUFFS[it.buff[0]].get_slice(" : ", 1)), "color": UiTheme.MOSS})
	return s


static func _upper(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


static func _dishes_with(id: String) -> Array:
	var out := []
	var seen := []
	for c: Dictionary in Db.COOKING:
		if c.needs.has(id) and c.out not in seen:
			seen.append(c.out)
			out.append({"icon": c.out, "known": Game.codex.has(c.out)})
	return out


static func _builds_with(id: String) -> Array:
	var out := []
	for b: String in Db.BUILDS:
		if out.size() < 6 and Db.BUILDS[b].cout.any(func(c: Dictionary) -> bool: return c.has(id)):
			out.append({"icon": "plan_" + b})
	return out


static func craft_icon(recipe: String, metal: String) -> String:
	return "%s_%s" % [recipe, metal]


static func craft_fiche(recipe: String, metal: String, quality := -1) -> Dictionary:
	var r: Dictionary = Db.RECIPES[recipe]
	var best: int = Game.codex.get("%s/%s" % [recipe, metal], 0) - 1
	var f := {"title": Db.craft_name({"recipe": recipe, "metal": metal, "quality": 0}).get_slice(" (", 0), "note": r.blurb, "art": craft_icon(recipe, metal)}
	var q := quality if quality >= 0 else best
	if q >= 0:
		f.stamp = [Db.QUALITIES[q].name, UiTheme.on_paper(Db.QUALITIES[q].color)]
	return f


static func _ore(n: int, metal: String) -> String:
	var m: String = Db.METALS[metal].name.to_lower()
	return "%d minerai%s %s%s" % [n, "s" if n > 1 else "", "d'" if m[0] in "ao" else "de ", m]


# --- Forge ------------------------------------------------------------------------------------------------------------

static func _first_metal() -> String:
	var best := "bronze"
	for m: String in Db.METAL_ORDER:
		if Game.stock.get(m, 0) >= 2:
			best = m
	return best


static func _recipes(t: int, a: Dictionary) -> Dictionary:
	var metal: String = Db.METAL_ORDER[t]
	var m: Dictionary = Db.METALS[metal]
	var has: int = Game.stock.get(metal, 0)
	var lvl: int = Chantier.first(Game.chantier, "forge").get("lvl", 0)
	var cold: bool = m.tier > FONTE[lvl]
	var rows := []
	for id: String in Db.RECIPES:
		var r: Dictionary = Db.RECIPES[id]
		var locked: bool = r.tier > Game.deepest + 1
		var best: int = Game.codex.get("%s/%s" % [id, metal], 0) - 1
		var ladder := []
		for q in Db.QUALITIES.size():
			ladder.append([Db.QUALITIES[q].name, Db.fair_price({"recipe": id, "metal": metal, "quality": q}), Db.QUALITIES[q].color, q <= best])
		var f := craft_fiche(id, metal)
		f.art_size = 154.0
		f.kicker = "%d coups de marteau, chauffe à %d %%" % [r.hits, roundi(m.melt * 100)]
		f.ladder = ladder
		f.needs = [{"icon": metal, "have": has, "need": r.ore}]
		f.needs_title = "Minerai nécessaire"
		f.verb = "Forger"
		f.why = "Il manque " + _ore(r.ore - has, metal)
		if cold:
			f.why = "Forge trop froide : il faut un " + ("fourneau" if m.tier <= FONTE[1] else "haut fourneau")
		if locked:
			f.unknown = "Recette inconnue"
			f.hint = "Descends plus bas pour l'apprendre."
			f.why = "Recette inconnue"
		var line := {"text": r.name if not locked else "???", "icon": craft_icon(id, metal), "known": not locked, "tag": "%d minerai%s" % [r.ore, "s" if r.ore > 1 else ""] if not locked else "", "off": locked or cold or has < r.ore, "verb": "Forger", "fiche": f, "act": func() -> String:
			var craft: ForgeGame = a.scene.craft
			Game.pay({metal: r.ore}, func(ok: bool) -> void:
				if ok and is_instance_valid(craft):
					craft.start.call_deferred(id, metal))
			return "close"}
		if best >= 0:
			line.medal = best
		rows.append(line)
	return {"title": "Forger : %s" % m.name.to_lower(), "count": "%d en réserve" % has, "subtitle": "Souffle, martèle, trempe. La qualité fait le prix.", "layout": "grille", "cols": 3, "foot": 50.0, "rows": rows, "money": false, "tabs_hint": "Métal"}


# --- Boutiques ----------------------------------------------------------------------------------------------------------

static func _merchant(_t: int) -> Dictionary:
	var rows := []
	for id: String in Db.ITEMS:
		var it: Dictionary = Db.ITEMS[id]
		if not it.get("shop", false):
			continue
		var f := item_fiche(id)
		f.stats = f.stats + [{"icon": "sac", "label": "Déjà dans ta besace", "value": "×%d" % Game.pouch.get(id, 0)}]
		f.art_size = 196.0
		f.needs = [{"icon": "piece", "have": Game.money, "need": it.price}]
		f.needs_title = "Prix"
		f.verb = "Acheter"
		f.why = "Il manque %d or" % (it.price - Game.money)
		rows.append({"text": it.name, "icon": id, "n": Game.pouch.get(id, 0), "tag": "%d or" % it.price, "off": Game.money < it.price, "verb": "Acheter", "fiche": f, "act": func() -> void:
			if Game.buy(id):
				Sfx.ui("piece", -4.0)})
	return {"title": "Provisions", "subtitle": "Un fagot par camp, et une corde au cas où.", "layout": "grille", "cols": 3, "foot": 50.0, "rows": rows}


static func _upgrades(_t: int) -> Dictionary:
	var rows := []
	for id: String in Db.UPGRADES:
		var u: Dictionary = Db.UPGRADES[id]
		var lvl: int = Game.levels[id]
		var maxed: bool = lvl >= u.costs.size()
		var lab: Array = STAT_LABELS[id]
		var now: String = lab[1] % u.values[lvl]
		var f := {"title": u.name, "kicker": "Niveau %d sur %d" % [lvl + 1, u.values.size()], "note": u.blurb, "stats": [{"icon": id, "label": lab[0], "value": now if maxed else "%s  ›  %s" % [now, lab[1] % u.values[lvl + 1]], "color": UiTheme.INK if maxed else UiTheme.MOSS}]}
		var line := {"text": u.name, "icon": id, "pips": [lvl + 1, u.values.size()], "fiche": f}
		if maxed:
			f.stamp = ["Au maximum", UiTheme.RUST]
		else:
			var needs := []
			var missing := []
			for k: String in u.costs[lvl]:
				var have: int = Game.money if k == "or" else Game.stock.get(k, 0)
				var need: int = u.costs[lvl][k]
				needs.append({"icon": "piece" if k == "or" else k, "have": have, "need": need, "known": k == "or" or Game.codex.has(k)})
				if have < need:
					missing.append("%d or" % (need - have) if k == "or" else _ore(need - have, k))
			f.needs = needs
			f.needs_title = "Pour le niveau %d" % (lvl + 2)
			f.verb = "Améliorer"
			f.why = "Il manque " + " et ".join(missing)
			line.off = not Game.can_upgrade(id)
			line.verb = "Améliorer"
			line.act = func() -> void:
				if Game.upgrade(id):
					Sfx.ui("fanfare", -8.0)
					Sfx.ui("enclume", -10.0)
		rows.append(line)
	return {"title": "Établi", "subtitle": "De l'or, du minerai, un peu d'huile de coude.", "layout": "grille", "cols": 3, "foot": 50.0, "rows": rows}


static func _shelf(_t: int, a: Dictionary) -> Dictionary:
	var slot: int = a.slot
	var cur: Variant = Game.shelf[slot]
	if cur:
		return _price(cur, slot, a)
	var rows := []
	for i in Game.crafted.size():
		var it: Dictionary = Game.crafted[i]
		var f := craft_fiche(it.recipe, it.metal, it.quality)
		var mem: Dictionary = Game.price_memory.get("%s/%s/%d" % [it.recipe, it.metal, it.quality], {})
		f.kicker = _quality(it)
		f.stats = _memory_stats(mem)
		f.verb = "Exposer"
		rows.append({"text": Db.craft_name(it), "icon": craft_icon(it.recipe, it.metal), "medal": it.quality, "verb": "Exposer", "fiche": f, "act": func() -> void:
			# Premier prix volontairement approximatif : c'est au joueur de trouver le bon.
			Game.shelve(it, slot, mem.ok if mem.has("ok") else maxi(1, roundi(Db.fair_price(it) * randf_range(0.6, 0.9))))
			Sfx.ui("ramasse", -6.0)})
	return {"title": "Présentoir %d" % (slot + 1), "count": "%d à vendre" % rows.size(), "subtitle": "Choisis un objet à exposer.", "layout": "grille", "cols": 4, "lines": 3, "cell": 140.0, "rows": rows, "empty": "Rien à vendre.\nVa forger, les clients attendent.", "fiche": {"art": "raty", "title": "Vitrine vide", "note": "Une étagère vide ne nourrit pas son gobelin."} if rows.is_empty() else {}}


static func _quality(it: Dictionary) -> String:
	return "Qualité : %s" % Db.QUALITIES[it.quality].name.to_lower() + (", %s serti" % Db.item_name(it.gem).to_lower() if it.get("gem", "") else "")


static func _memory_stats(mem: Dictionary) -> Array:
	var s := []
	if mem.has("ok"):
		s.append({"icon": "piece", "label": "Déjà vendu", "value": "%d or" % mem.ok, "color": UiTheme.MOSS})
	if mem.has("non"):
		s.append({"icon": "piece", "label": "Refusé", "value": "%d or" % mem.non, "color": UiTheme.RUST})
	return s


static func _price(cur: Dictionary, slot: int, a: Dictionary) -> Dictionary:
	var mem: Dictionary = Game.price_memory.get("%s/%s/%d" % [cur.recipe, cur.metal, cur.quality], {})
	var f := craft_fiche(cur.recipe, cur.metal, cur.quality)
	f.kicker = _quality(cur)
	f.scale = {"price": cur.price}
	f.merge({"note": "Personne n'a encore vu ce prix. Regarde bien leur tête."} if mem.is_empty() else {"note": "Tu te souviens de leurs têtes :"}, true)
	f.scale.merge(mem)
	var nudge := func(part: float) -> Callable:
		return func(d: int) -> void: Game.set_price(slot, maxi(1, cur.price + d * maxi(1, roundi(Db.fair_price(cur) * part))))
	return {"title": "Fixer le prix", "subtitle": "Les clients réagissent, et tu t'en souviens.", "row_h": 74.0, "fiche": f, "rows": [
		{"text": "Prix", "right": "%s or" % UiTheme.num(cur.price), "adjust": nudge.call(0.05)},
		{"text": "Au chouïa près", "right": "± %d" % maxi(1, roundi(Db.fair_price(cur) * 0.01)), "adjust": nudge.call(0.01)},
		{"text": "Garder ce prix", "act": func() -> String:
			Game.save_game()
			Sfx.ui("piece", -6.0)
			return "close"},
		{"text": "Retirer de la vitrine", "act": func() -> void:
			Game.unshelve(slot)},
	]}


# --- Descente et camp ---------------------------------------------------------------------------------------------------

static func _dive(_t: int) -> Dictionary:
	var rows := []
	for i in Db.STRATA.size():
		var s: Dictionary = Db.STRATA[i]
		var open_: bool = i <= Game.deepest
		var line := {"text": s.name, "art": "strate_%d" % i, "known": open_, "off": not open_, "fiche": {"unknown": "Plus bas, le noir", "hint": "Traverse l'étage du dessus pour ouvrir la route.", "why": "Pas encore atteint", "verb": "Descendre"}}
		if open_:
			line.fiche = {"title": s.name, "kicker": "Étage %d" % (i + 1), "note": s.sub, "verb": "Descendre", "strip": [
				{"title": "On y mine", "items": s.ores.keys().map(func(k: String) -> Dictionary: return {"icon": k, "known": Game.codex.has(k)})},
				{"title": "On y croise", "items": s.mobs.keys().map(func(k: String) -> Dictionary: return {"icon": k, "known": Game.bestiary.get(k, 0) > 0})},
				{"title": "Tu emportes", "size": 64.0, "empty": "Rien du tout. Courageux.", "items": Game.pouch.keys().slice(0, 7).map(func(k: String) -> Dictionary: return {"icon": k, "n": Game.pouch[k]})}]}
		line.verb = "Descendre"
		line.act = func() -> String:
			Events.request_scene.emit("grotte", {"stratum": i})
			return "close"
		rows.append(line)
	return {"title": "La grotte", "count": "%d / %d" % [mini(Game.deepest + 1, rows.size()), rows.size()], "layout": "strates", "rows": rows, "money": false}


static func _camp(_t: int, a: Dictionary) -> Dictionary:
	var camp: Camp = a.camp
	var p: Player = a.player
	var rows := [{"text": "Dormir", "icon": "lit", "off": camp.rested, "verb": "Dormir", "fiche": {"title": "Dormir un peu", "kicker": "Une seule fois par feu", "note": "Une oreille ouverte. Elles sont grandes, ça compte double.", "verb": "Dormir", "why": "Déjà fait, le feu baisse", "stats": [{"icon": "coeur", "label": "Points de vie", "value": "%d  ›  %d" % [ceili(p.hp), int(p.max_hp())], "color": UiTheme.MOSS}, {"icon": "eclair", "label": "Endurance", "value": "au maximum", "color": UiTheme.MOSS}]}, "act": func() -> void:
		camp.rested = true
		p.heal(9999)
		p.stamina = p.max_stamina()
		Sfx.ui("soin", -2.0)}]
	for c: Dictionary in Db.COOKING:
		var out: Dictionary = Db.ITEMS[c.out]
		var f := _dish_fiche(c)
		var ok: bool = f.ready
		f.verb = "Cuisiner"
		f.why = "Il manque des ingrédients"
		rows.append({"text": out.name, "icon": c.out, "known": ok or Game.codex.has(c.out), "off": not ok, "verb": "Cuisiner", "fiche": f, "act": func() -> void:
			for k: String in c.needs:
				Game.take(Game.bag, k, c.needs[k])
			Game.give(Game.pouch, c.out)
			p.quick = c.out
			Sfx.ui("mange", -4.0)
			Events.toast.emit("%s : prêt à manger" % out.name, UiTheme.GOOD)})
	return {"title": "Camp", "subtitle": "Tout se mange. Certaines choses une seule fois.", "layout": "grille", "cols": 4, "cell": 140.0, "foot": 30.0, "rows": rows, "money": false}


static func _dish_fiche(c: Dictionary, store: Dictionary = Game.bag) -> Dictionary:
	var out: Dictionary = Db.ITEMS[c.out]
	var needs := []
	var ready := true
	for k: String in c.needs:
		var have: int = store.get(k, 0)
		ready = ready and have >= c.needs[k]
		needs.append({"icon": k, "have": have, "need": c.needs[k], "known": have > 0 or Game.codex.has(k)})
	return {"title": out.name, "kicker": "Plat cuisiné", "note": out.blurb, "unknown": "Plat jamais goûté", "hint": "Réunis les ingrédients au coin d'un feu.", "stats": _item_stats(out), "needs": needs, "needs_title": "Ingrédients", "art_size": 190.0, "ready": ready}


# --- Carnet -------------------------------------------------------------------------------------------------------------

static func _notebook(t: int) -> Dictionary:
	match t:
		0: return _bag()
		1: return _works()
		2: return _bestiary()
	return _cookbook()


static func _bag() -> Dictionary:
	var rows := []
	for src: Array in [[Game.bag, "Dans le sac"], [Game.pouch, "Dans la besace"], [Game.stock, "Dans la réserve"]]:
		for k: String in src[0]:
			var f := item_fiche(k)
			f.kicker = "%s : %d" % [src[1], src[0][k]]
			rows.append({"text": Db.item_name(k), "icon": k, "n": src[0][k], "fiche": f})
	var full := int(Game.stat("sac"))
	return {"title": "Réserve", "count": "Sac %d / %d" % [Game.bag_count(), full], "layout": "grille", "cols": 5, "lines": 4, "cell": 112.0, "rows": rows, "empty": "Rien. Le vide. Des miettes.", "fiche": {"art": "raty", "title": "Poches vides", "note": "La grotte est juste à côté."} if rows.is_empty() else {}}


static func _works() -> Dictionary:
	var rows := []
	var found := 0
	for metal: String in Db.METAL_ORDER:
		for id: String in Db.RECIPES:
			var best: int = Game.codex.get("%s/%s" % [id, metal], 0) - 1
			var f := craft_fiche(id, metal)
			var line := {"text": Db.RECIPES[id].name, "icon": craft_icon(id, metal), "known": best >= 0, "fiche": f}
			if best >= 0:
				found += 1
				line.medal = best
				f.kicker = "Meilleure version : %s" % Db.QUALITIES[best].name.to_lower()
				f.stats = [{"icon": "piece", "label": "Prix estimé", "value": "%s or" % UiTheme.num(Db.fair_price({"recipe": id, "metal": metal, "quality": best}))}] + _memory_stats(Game.price_memory.get("%s/%s/%d" % [id, metal, best], {}))
				if best < Db.QUALITIES.size() - 1:
					f.stats.append({"icon": "piece", "label": "En chef-d'œuvre", "value": "%s or" % UiTheme.num(Db.fair_price({"recipe": id, "metal": metal, "quality": Db.QUALITIES.size() - 1})), "color": UiTheme.RUST})
			else:
				f.unknown = "Jamais forgé"
				f.hint = "Une forme griffonnée dans la marge. Le métal, lui, est à deviner." if not Game.codex.has(metal) else "Tu as déjà vu ce métal : %s. Au fourneau !" % Db.METALS[metal].name.to_lower()
			rows.append(line)
	return {"title": "Œuvres", "count": "%d / %d forgées" % [found, rows.size()], "layout": "grille", "cols": 6, "lines": 5, "rows": rows}


static func _bestiary() -> Dictionary:
	var rows := []
	var seen := 0
	for id: String in Db.MOBS:
		var n: int = Game.bestiary.get(id, 0)
		var d: Dictionary = Db.MOBS[id]
		seen += int(n > 0)
		var f := {"title": d.name, "tally": n, "note": d.note, "unknown": "Pas encore rencontré", "hint": "On entend gratter, en dessous.", "art_size": 236.0}
		# On connaît mieux la bête à force d'en vaincre.
		f.stats = [
			{"icon": "coeur", "label": "Points de vie", "value": d.hp if n >= 3 else "à 3 vaincus", "color": UiTheme.INK if n >= 3 else UiTheme.DIM},
			{"icon": "degats", "label": "Dégâts", "value": d.dmg if n >= 3 else "à 3 vaincus", "color": UiTheme.INK if n >= 3 else UiTheme.DIM}]
		var strip := []
		for k: String in d.drop:
			strip.append({"icon": k, "known": Game.codex.has(k)})
			for x: Dictionary in _dishes_with(k):
				strip.append(x)
		f.strip = {"title": "Se cuisine en", "items": strip}
		rows.append({"text": d.name if n else "???", "icon": id, "known": n > 0, "n": 0, "fiche": f})
	return {"title": "Bestiaire", "count": "%d / %d croisés" % [seen, rows.size()], "subtitle": "D'abord on tape. Ensuite on goûte.", "layout": "grille", "cols": 3, "foot": 30.0, "rows": rows}


static func _cookbook() -> Dictionary:
	var rows := []
	var by_dish := {}
	for c: Dictionary in Db.COOKING:
		if not by_dish.has(c.out):
			by_dish[c.out] = c
	var known := 0
	for id: String in by_dish:
		var f := _dish_fiche(by_dish[id])
		f.always = true
		f.needs_title = "Ingrédients (dans le sac / il faut)"
		if not Game.codex.has(id):
			f.stats = []
		known += int(Game.codex.has(id))
		rows.append({"text": Db.ITEMS[id].name if Game.codex.has(id) else "???", "icon": id, "known": Game.codex.has(id), "fiche": f})
	return {"title": "Cuisine", "count": "%d / %d goûtés" % [known, rows.size()], "subtitle": "Se prépare au feu d'un camp, ou à la cuisine de l'atelier.", "layout": "grille", "cols": 3, "foot": 30.0, "rows": rows}


# --- Pause, réglages, titre ---------------------------------------------------------------------------------------------

static func _summary() -> Dictionary:
	var works := Game.codex.keys().filter(func(k: String) -> bool: return "/" in k).size()
	var kills := 0
	for k: String in Game.bestiary:
		kills += Game.bestiary[k]
	return {"art": "raty", "title": "Raty, forgeron", "kicker": "Jour %d" % Game.day, "note": Db.STRATA[mini(Game.deepest, Db.STRATA.size() - 1)].sub, "stats": [
		{"icon": "piece", "label": "En caisse", "value": "%s or" % UiTheme.num(Game.money)},
		{"icon": "lanterne", "label": "Au plus profond", "value": Db.STRATA[mini(Game.deepest, Db.STRATA.size() - 1)].name},
		{"icon": "epee_fer", "label": "Pièces forgées", "value": "%d / %d" % [works, Db.RECIPES.size() * Db.METALS.size()]},
		{"icon": "degats", "label": "Créatures vaincues", "value": kills}]}


static func _pause(_t: int, a: Dictionary) -> Dictionary:
	var rows := [
		{"text": "Reprendre", "act": func() -> String: return "close"},
		{"text": "Ouvrir le carnet", "act": func() -> void: Events.open_menu.emit("sac", {})},
		{"text": "Joueurs de la partie" if Net.active() else "Inviter des amis", "right": "%d / %d" % [Net.players.size(), Net.MAX_PLAYERS] if Net.active() else "", "act": func() -> void: Events.open_menu.emit("inviter", {})},
		{"text": "Réglages et commandes", "act": func() -> void: Events.open_menu.emit("reglages", {})},
	]
	if Net.mode == Net.CLIENT:
		rows.append({"text": "Quitter la partie", "confirm": "Partir ? Tes affaires sont gardées", "act": func() -> void: Main.current.back_to_title()})
	if a.get("cave", false):
		rows.append({"text": "Abandonner la descente", "confirm": "Laisser la moitié du sac ?", "act": func() -> String:
			Events.request_scene.emit("forge", {"alive": false})
			return "close"})
	rows.append({"text": "Quitter le jeu", "confirm": "Quitter ? La descente sera perdue" if a.get("cave", false) else "Quitter ? C'est sauvegardé", "act": func() -> void:
		if not a.get("cave", false):
			Game.save_game()
		Net.leave()
		(Engine.get_main_loop() as SceneTree).quit()})
	return {"title": "Pause", "rows": rows, "row_h": 72.0, "money": false, "fiche": _summary()}


const KEYS := [["interact", "Interagir"], ["attack", "Frapper, miner"], ["block", "Parer"], ["swap", "Pioche ou arme"], ["jump", "Sauter"], ["dash", "Esquiver"], ["sprint", "Courir"], ["crouch", "S'accroupir"], ["use_item", "Utiliser l'objet"], ["next_item", "Objet suivant"], ["lantern", "Lanterne"], ["bag", "Carnet"]]


static func _settings(_t: int) -> Dictionary:
	var pct := func(v: float) -> String: return "%d %%" % roundi(v * 100)
	var num := func(k: String, stp: float, lo: float, hi: float) -> Callable:
		return func(d: int) -> void:
			Settings.set(k, clampf(snappedf(Settings.get(k) + d * stp, 0.01), lo, hi))
			Settings.apply()
			Settings.save()
	var flip := func(k: String) -> Callable:
		return func(_d: int) -> void:
			Settings.set(k, not Settings.get(k))
			Settings.apply()
			Settings.save()
	var oui := func(b: bool) -> String: return "Oui" if b else "Non"
	var part := func(k: String, lo: float, hi: float) -> float: return clampf((Settings.get(k) - lo) / (hi - lo), 0.0, 1.0)
	return {"title": "Réglages", "money": false, "row_h": 48.0, "fiche": {"title": "Commandes", "keys": KEYS, "note": "Manette ou clavier : l'affichage suit ce que tu tiens en main."}, "rows": [
		{"text": "Qualité graphique", "right": Settings.QUALITY_NAMES[Settings.quality], "desc": "Patate coupe le brouillard volumétrique. Haut vise une carte graphique milieu de gamme.", "adjust": func(d: int) -> void:
			Settings.quality = clampi(Settings.quality + d, 0, 3)
			Settings.apply()
			Settings.save()},
		{"text": "Volume", "right": pct.call(Settings.volume), "gauge": part.call("volume", 0.0, 1.0), "adjust": num.call("volume", 0.1, 0.0, 1.0)},
		{"text": "Sensibilité souris", "right": pct.call(Settings.mouse_sens), "gauge": part.call("mouse_sens", 0.2, 3.0), "adjust": num.call("mouse_sens", 0.1, 0.2, 3.0)},
		{"text": "Sensibilité manette", "right": pct.call(Settings.stick_sens), "gauge": part.call("stick_sens", 0.3, 3.0), "adjust": num.call("stick_sens", 0.1, 0.3, 3.0)},
		{"text": "Champ de vision", "right": "%d°" % Settings.fov, "gauge": part.call("fov", 65.0, 110.0), "adjust": num.call("fov", 5.0, 65.0, 110.0)},
		{"text": "Secousses d'écran", "right": pct.call(Settings.shake), "gauge": part.call("shake", 0.0, 1.5), "desc": "À zéro si ça te donne la nausée.", "adjust": num.call("shake", 0.25, 0.0, 1.5)},
		{"text": "Aide à la visée (manette)", "right": oui.call(Settings.aim_assist), "adjust": flip.call("aim_assist")},
		{"text": "Inverser l'axe vertical", "right": oui.call(Settings.invert_y), "adjust": flip.call("invert_y")},
		{"text": "Vibrations", "right": oui.call(Settings.rumble), "adjust": flip.call("rumble")},
		{"text": "Plein écran", "right": oui.call(Settings.fullscreen), "adjust": flip.call("fullscreen")},
		{"text": "Synchro verticale", "right": oui.call(Settings.vsync), "adjust": flip.call("vsync")},
	]}


static func _title(_t: int, a: Dictionary) -> Dictionary:
	var rows := []
	if Game.has_save():
		rows.append({"text": "Continuer", "right": "Jour %d" % Game.day, "act": func() -> String:
			a.start.call()
			return "close"})
	var fresh := {"text": "Nouvelle partie", "act": func() -> String:
		Game.reset()
		a.start.call()
		return "close"}
	if Game.has_save():
		# Un nouveau monde n'efface plus l'ancien : il reste dans « Mes mondes ».
		fresh.confirm = "Commencer un autre monde ?"
	rows.append(fresh)
	if Worlds.list().size() > 1:
		rows.append({"text": "Mes mondes", "act": func() -> void: Events.open_menu.emit("mondes", a)})
	rows.append({"text": "Jouer à plusieurs", "act": func() -> void: Events.open_menu.emit("plusieurs", a)})
	rows.append({"text": "Réglages", "act": func() -> void: Events.open_menu.emit("reglages", {})})
	rows.append({"text": "Quitter", "act": func() -> void: (Engine.get_main_loop() as SceneTree).quit()})
	return {"title": "Dungeon Raty", "rows": rows}


# --- Mondes et parties à plusieurs ----------------------------------------------------------------------------------------

static func _worlds(_t: int, a: Dictionary) -> Dictionary:
	var rows := []
	for w: Dictionary in Worlds.list().slice(0, 9):
		var folk: String = "%d gobelin%s" % [w.joueurs, "s" if w.joueurs > 1 else ""]
		rows.append({"text": w.nom, "right": "Jour %d" % w.jour, "verb": "Ouvrir", "fiche": {"art": "raty", "title": w.nom, "kicker": "Jour %d, %s" % [w.jour, folk], "note": "Dernière visite le %s." % Time.get_date_string_from_unix_time(w.quand + Time.get_time_zone_from_system().bias * 60), "verb": "Ouvrir"}, "act": func() -> String:
			if not Game.open_world(w.id):
				Events.toast.emit("Ce monde est illisible", UiTheme.BAD)
				return ""
			Main.current.leave_title(a.get("host", false))
			return ""})
	if a.get("host", false):
		rows.append({"text": "Un monde tout neuf", "verb": "Commencer", "fiche": {"art": "raty", "title": "Un monde tout neuf", "note": "Un camp minuscule, de la roche partout, et des amis pour creuser.", "verb": "Commencer"}, "act": func() -> void:
			Game.reset()
			Main.current.leave_title(true)})
	return {"title": "Quel monde ouvrir ?" if a.get("host", false) else "Mes mondes", "subtitle": "Chacun garde ses gobelins, leurs sacs et leurs coffres.", "rows": rows, "money": false}


## Une fois dans la partie : qui est là, et l'adresse à donner.
static func _invite(_t: int) -> Dictionary:
	var rows := []
	if Net.mode == Net.OFF:
		rows.append({"text": "Ouvrir la partie", "verb": "Ouvrir", "act": func() -> void:
			var err := Net.host()
			if err:
				Events.toast.emit(err, UiTheme.BAD)
			else:
				Sfx.ui("cloche", -6.0)})
		return {"title": "Inviter des amis", "subtitle": "Ton monde s'ouvre à %d autres gobelins." % (Net.MAX_PLAYERS - 1), "rows": rows, "money": false, "fiche": {"art": "raty", "title": "La porte est fermée", "note": "Ouvre-la et donne ton adresse. Le monde reste chez toi : c'est ton ordinateur qui le garde."}}
	var clip := func(s: String) -> Callable:
		return func() -> void:
			DisplayServer.clipboard_set(s)
			Events.toast.emit("Adresse copiée", UiTheme.GOOD)
	if Net.mode == Net.HOST:
		for ip: String in Net.local_addresses().slice(0, 2):
			rows.append({"text": "Même réseau", "right": Net.with_port(ip), "verb": "Copier", "act": clip.call(Net.with_port(ip))})
		if Net.upnp_busy:
			rows.append({"text": "Par Internet", "right": "La box réfléchit…", "off": true})
		elif Net.public_address == "refus":
			rows.append({"text": "Par Internet", "right": "La box a refusé", "off": true})
		elif Net.public_address:
			rows.append({"text": "Par Internet", "right": Net.public_address, "verb": "Copier", "act": clip.call(Net.public_address)})
		else:
			rows.append({"text": "Ouvrir à Internet", "confirm": "Ouvrir un port de ta box ?", "act": func() -> void: Net.open_router()})
	for id: int in Net.players:
		var p: Dictionary = Net.players[id]
		var line := {"text": p.nom, "right": "toi" if id == Net.me() else ("à la forge" if p.lieu == "forge" else (Db.STRATA[p.lieu.get_slice(":", 1).to_int()].name if p.lieu.begins_with("grotte") else "arrive…"))}
		if Net.mode == Net.HOST and id != 1:
			line.confirm = "Renvoyer %s ?" % p.nom
			line.act = func() -> void: Net.kick(id)
		rows.append(line)
	var how := "Sur le même réseau, tes amis te voient tout seuls dans « Jouer à plusieurs ». Par Internet, il faut ouvrir la box, ou le port UDP %d à la main." % Net.port
	return {"title": Game.world_name, "count": "%d / %d" % [Net.players.size(), Net.MAX_PLAYERS], "rows": rows, "row_h": 62.0, "money": false, "fiche": {"art": "raty", "title": "La porte est ouverte", "note": how if Net.mode == Net.HOST else "Le monde est gardé chez l'hôte. Ton sac et ton coffre t'y attendront."}}


static func _together(_t: int, m: ListMenu) -> Dictionary:
	var rows := [
		{"text": "Ton nom", "edit": func(s: String) -> void:
			Net.nick = s
			Net.players[1].nom = Net.clean_name(s)
			Net.save_profile(), "value": Net.nick, "max": 14, "hint": "Gobelin"},
		{"text": "Héberger", "right": "choisir un monde", "verb": "Héberger", "act": func() -> void: Events.open_menu.emit("mondes", {"host": true})},
		{"text": "Adresse", "edit": func(s: String) -> void: Net.last_address = s, "value": Net.last_address, "max": 40, "keys": "0123456789.:abcdefghijklmnopqrstuvwxyz-", "hint": "192.168.1.20"},
	]
	var go := func(address: String) -> void:
		var err := Net.join(address)
		if err:
			Events.toast.emit(err, UiTheme.BAD)
		else:
			Events.open_menu.emit("attente", {})
	rows.append({"text": "Rejoindre cette adresse", "off": Net.last_address.strip_edges() == "", "verb": "Rejoindre", "act": func() -> void: go.call(Net.last_address)})
	for address: String in Net.lan:
		var g: Dictionary = Net.lan[address]
		rows.append({"text": g.nom, "right": "%d / %d" % [g.joueurs, Net.MAX_PLAYERS], "verb": "Rejoindre", "act": func() -> void: go.call(address)})
	m.set_meta("lan", Net.lan.size())
	var near := "Une partie proche apparaît ci-dessous dès qu'un ami du même réseau l'ouvre." if Net.lan.is_empty() else "Des voisins forgent déjà."
	return {"title": "À plusieurs", "subtitle": near, "rows": rows, "row_h": 66.0, "money": false, "fiche": {"art": "raty", "title": "%d gobelins au plus" % Net.MAX_PLAYERS, "note": "L'hôte garde le monde, l'atelier et la caisse commune. Chacun garde son sac, son équipement et son coffre, et les retrouve en revenant."}}


static func _waiting(_t: int, m: ListMenu) -> Dictionary:
	return {"title": "On toque à la porte…", "subtitle": Net.last_address, "money": false, "rows": [{"text": "Laisser tomber", "act": func() -> void:
		Net.leave()
		m.close()}], "fiche": {"art": "raty", "title": "Patience", "note": "Raty colle son oreille contre la roche."}}


# --- Coffre personnel ---------------------------------------------------------------------------------------------------------

## "epee/fer/2" ou "epee/fer/2/rubis" -> {recipe, metal, quality, gem}, ou {} pour un simple objet.
static func _chest_craft(k: String) -> Dictionary:
	var p := k.split("/")
	if p.size() < 3:
		return {}
	var it := {"recipe": p[0], "metal": p[1], "quality": int(p[2])}
	if p.size() > 3:
		it.gem = p[3]
	return it


static func _chest(t: int) -> Dictionary:
	var rows := []
	if t == 0:
		for k: String in Game.chest:
			var it := _chest_craft(k)
			var f := item_fiche(k) if it.is_empty() else craft_fiche(it.recipe, it.metal, it.quality)
			f.kicker = "Dans ton coffre : %d" % Game.chest[k]
			if it.has("gem"):
				f.note = _quality(it)
			f.verb = "Reprendre"
			var to_pouch: bool = it.is_empty() and Db.ITEMS.has(k) and (Db.ITEMS[k].has("use") or Db.ITEMS[k].get("shop", false))
			f.stats = f.get("stats", []) + [{"icon": "sac", "label": "Ira dans", "value": "ta besace" if to_pouch else "la réserve commune"}]
			rows.append({"text": f.title, "icon": k if it.is_empty() else craft_icon(it.recipe, it.metal), "n": Game.chest[k], "verb": "Reprendre", "fiche": f, "act": func() -> void:
				if not Game.take(Game.chest, k):
					return
				if not it.is_empty():
					Game.add_craft(it)
				else:
					Game.give(Game.pouch if to_pouch else Game.stock, k)
				Sfx.ui("ramasse", -6.0)})
	else:
		for src: Array in [[Game.pouch, "Dans ta besace"], [Game.stock, "Dans la réserve commune"]]:
			for k: String in src[0]:
				var f := item_fiche(k)
				f.kicker = "%s : %d" % [src[1], src[0][k]]
				f.verb = "Mettre à l'abri"
				rows.append({"text": f.title, "icon": k, "n": src[0][k], "verb": "Déposer", "fiche": f, "act": func() -> void:
					if is_same(src[0], Game.stock):
						Game.pay({k: 1}, func(ok: bool) -> void:
							if ok:
								Game.give(Game.chest, k))
					elif Game.take(src[0], k):
						Game.give(Game.chest, k)
					Sfx.ui("ramasse", -6.0)})
		var seen := {}
		for it: Dictionary in Game.crafted:
			var k: String = "%s/%s/%d" % [it.recipe, it.metal, it.quality] + ("/" + it.gem if it.get("gem", "") else "")
			if seen.has(k):
				continue
			seen[k] = true
			var f := craft_fiche(it.recipe, it.metal, it.quality)
			f.kicker = "Forgé, pas encore vendu"
			f.verb = "Garder pour moi"
			rows.append({"text": f.title, "icon": craft_icon(it.recipe, it.metal), "medal": it.quality, "verb": "Déposer", "fiche": f, "act": func() -> void:
				Shared.ask("retirer_forge", {"it": it}, func(ok: Variant) -> void:
					if ok:
						Game.stash(k))
				Sfx.ui("ramasse", -6.0)})
	return {"title": "Ton coffre", "subtitle": "Rien qu'à toi. Les autres n'ont pas la clé.", "layout": "grille", "cols": 5, "lines": 4, "cell": 112.0, "rows": rows, "money": false, "empty": "Coffre vide.\nUne araignée y dort." if t == 0 else "Rien à ranger.", "fiche": {"art": "raty", "title": "Ton coffre", "note": "Ce que tu mets ici, personne ne le vend à ta place."} if rows.is_empty() else {}}
