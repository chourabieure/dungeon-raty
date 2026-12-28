class_name Menus
extends RefCounted
## Contenu de tous les menus. Chaque fonction renvoie un ListMenu configuré ; aucune logique d'affichage ici.


static func open(id: String, a: Dictionary) -> ListMenu:
	var m := ListMenu.new()
	match id:
		"marchand": m.build = _merchant
		"ameliorations": m.build = _upgrades
		"recettes":
			var st := {"metal": _first_metal()}
			m.build = _recipes.bind(st, a)
		"vitrine":
			var st := {"price": 0, "pick": null}
			m.build = _shelf.bind(st, a)
		"camp": m.build = _camp.bind(a)
		"descente": m.build = _dive
		"sac":
			m.tabs = ["Réserve", "Bestiaire", "Cuisine"]
			m.build = _bag
		"pause": m.build = _pause.bind(a)
		"reglages": m.build = _settings
		"titre":
			m.build = _title.bind(a)
			m.closable = false
	return m


static func _merchant(_t: int) -> Dictionary:
	var rows := []
	for id: String in Db.ITEMS:
		var it: Dictionary = Db.ITEMS[id]
		if it.get("shop", false):
			rows.append({"text": "%s   ×%d" % [it.name, Game.pouch.get(id, 0)], "right": "%d or" % it.price, "desc": it.blurb + (" Rend %d PV." % it.heal if it.has("heal") else ""), "off": Game.money < it.price, "act": func() -> void:
				if Game.buy(id):
					Sfx.ui("piece", -4.0)})
	return {"title": "Provisions", "subtitle": "Ce que tu emportes sous terre. Un fagot par camp, une corde au cas où.", "rows": rows}


static func _cost(c: Dictionary) -> String:
	var parts := []
	for k: String in c:
		parts.append("%d or" % c[k] if k == "or" else "%d %s" % [c[k], Db.METALS[k].name.to_lower()])
	return " + ".join(parts)


static func _upgrades(_t: int) -> Dictionary:
	var rows := []
	for id: String in Db.UPGRADES:
		var u: Dictionary = Db.UPGRADES[id]
		var lvl: int = Game.levels[id]
		var maxed: bool = lvl >= u.costs.size()
		var line := {"text": "%s   niv. %d" % [u.name, lvl + 1], "right": "Max" if maxed else _cost(u.costs[lvl]), "off": not Game.can_upgrade(id), "desc": u.blurb if maxed else "%s %s → %s" % [u.blurb, str(u.values[lvl]), str(u.values[lvl + 1])]}
		if not maxed:
			line.act = func() -> void:
				if Game.upgrade(id):
					Sfx.ui("fanfare", -8.0)
		rows.append(line)
	return {"title": "Établi", "subtitle": "Réserve : " + _stock_text(), "rows": rows}


static func _stock_text() -> String:
	var p := []
	for m: String in Db.METAL_ORDER:
		if Game.stock.get(m, 0) > 0:
			p.append("%d %s" % [Game.stock[m], Db.METALS[m].name.to_lower()])
	return ", ".join(p) if p else "aucun minerai"


static func _first_metal() -> String:
	var best := "bronze"
	for m: String in Db.METAL_ORDER:
		if Game.stock.get(m, 0) >= 2:
			best = m
	return best


static func _recipes(_t: int, st: Dictionary, a: Dictionary) -> Dictionary:
	var rows := [{"text": "Métal", "right": "%s (%d)" % [Db.METALS[st.metal].name, Game.stock.get(st.metal, 0)], "rcolor": Db.METALS[st.metal].color.lerp(Color.WHITE, 0.25), "desc": "Plus le métal est rare, plus il fond haut et plus le marteau va vite.", "adjust": func(d: int) -> void:
		st.metal = Db.METAL_ORDER[posmod(Db.METAL_ORDER.find(st.metal) + d, Db.METAL_ORDER.size())]}]
	for id: String in Db.RECIPES:
		var r: Dictionary = Db.RECIPES[id]
		var locked: bool = r.tier > Game.deepest + 1
		var has: int = Game.stock.get(st.metal, 0)
		var fair := Db.fair_price({"recipe": id, "metal": st.metal, "quality": 1})
		rows.append({"text": r.name if not locked else "???", "right": "%d minerai" % r.ore if not locked else "Descends plus bas", "off": locked or has < r.ore, "desc": "" if locked else "%s Vaut environ %d or en qualité correcte." % [r.blurb, fair], "act": func() -> String:
			Game.take(Game.stock, st.metal, r.ore)
			(a.scene as ForgeScene).craft.start.call_deferred(id, st.metal)
			return "close"})
	return {"title": "Forger", "subtitle": "Souffle, martèle, trempe. La qualité fait le prix.", "rows": rows, "money": false}


static func _shelf(_t: int, st: Dictionary, a: Dictionary) -> Dictionary:
	var slot: int = a.slot
	var cur: Variant = Game.shelf[slot]
	var rows := []
	if cur:
		var key := "%s/%s/%d" % [cur.recipe, cur.metal, cur.quality]
		var mem: Dictionary = Game.price_memory.get(key, {})
		var hint := "Personne n'a encore vu ce prix."
		if not mem.is_empty():
			hint = " ".join([("Déjà vendu %d or." % mem.ok) if mem.has("ok") else "", ("Refusé à %d or." % mem.non) if mem.has("non") else ""]).strip_edges()
		var stp := maxi(1, roundi(Db.fair_price(cur) * 0.05))
		rows.append({"text": "Prix", "right": "%d or" % cur.price, "desc": hint, "adjust": func(d: int) -> void: cur.price = maxi(1, cur.price + d * stp)})
		rows.append({"text": "Valider ce prix", "act": func() -> String:
			Game.save_game()
			return "close"})
		rows.append({"text": "Retirer de la vitrine", "act": func() -> void:
			Game.crafted.append({"recipe": cur.recipe, "metal": cur.metal, "quality": cur.quality})
			Game.shelf[slot] = null
			a.scene.refresh_shelf()})
		return {"title": Db.craft_name(cur), "subtitle": "Fixe le prix. Les clients réagissent, et tu t'en souviens.", "rows": rows}
	for i in Game.crafted.size():
		var it: Dictionary = Game.crafted[i]
		rows.append({"text": Db.craft_name(it), "color": Db.QUALITIES[it.quality].color, "act": func() -> void:
			Game.crafted.remove_at(i)
			var e := it.duplicate()
			var mem: Dictionary = Game.price_memory.get("%s/%s/%d" % [it.recipe, it.metal, it.quality], {})
			# Premier prix volontairement approximatif : c'est au joueur de trouver le bon.
			e.price = mem.ok if mem.has("ok") else maxi(1, roundi(Db.fair_price(it) * randf_range(0.6, 0.9)))
			Game.shelf[slot] = e
			a.scene.refresh_shelf()
			Sfx.ui("ramasse", -6.0)})
	if rows.is_empty():
		rows.append({"text": "Rien à vendre : va forger", "off": true})
	return {"title": "Vitrine", "subtitle": "Choisis un objet à exposer.", "rows": rows}


static func _dive(_t: int) -> Dictionary:
	var rows := []
	for i in Db.STRATA.size():
		if i > Game.deepest:
			break
		var s: Dictionary = Db.STRATA[i]
		var ores := ", ".join(s.ores.keys().map(func(k: String) -> String: return Db.METALS[k].name))
		rows.append({"text": "%d. %s" % [i + 1, s.name], "right": ores, "desc": s.sub, "act": func() -> String:
			Events.request_scene.emit("grotte", {"stratum": i})
			return "close"})
	var p := []
	for k: String in Game.pouch:
		p.append("%d %s" % [Game.pouch[k], Db.item_name(k).to_lower()])
	return {"title": "La grotte", "subtitle": "Tu emportes : " + (", ".join(p) if p else "rien du tout. Courageux."), "rows": rows, "money": false}


static func _camp(_t: int, a: Dictionary) -> Dictionary:
	var camp: Camp = a.camp
	var p: Player = a.player
	var rows := [{"text": "Dormir un peu", "right": "PV au maximum" if not camp.rested else "Déjà fait", "off": camp.rested, "desc": "Une seule fois par feu.", "act": func() -> void:
		camp.rested = true
		p.heal(9999)
		p.stamina = p.max_stamina()
		Sfx.ui("soin", -2.0)}]
	for c: Dictionary in Db.COOKING:
		var ok := true
		var need := []
		for k: String in c.needs:
			need.append("%d %s" % [c.needs[k], Db.item_name(k).to_lower()])
			if Game.bag.get(k, 0) < c.needs[k]:
				ok = false
		var out: Dictionary = Db.ITEMS[c.out]
		rows.append({"text": out.name, "right": " + ".join(need), "off": not ok, "desc": "%s Rend %d PV.%s" % [out.blurb, out.heal, " " + Db.BUFFS[out.buff[0]] + "." if out.has("buff") else ""], "act": func() -> void:
			for k: String in c.needs:
				Game.take(Game.bag, k, c.needs[k])
			Game.give(Game.pouch, c.out)
			p.quick = c.out
			Sfx.ui("mange", -4.0)
			Events.toast.emit("%s : prêt à manger" % out.name, UiTheme.GOOD)})
	return {"title": "Camp", "subtitle": "Tout se mange. Certaines choses une seule fois.", "rows": rows, "money": false}


static func _bag(t: int) -> Dictionary:
	var rows := []
	if t == 0:
		for src: Dictionary in [Game.bag, Game.stock, Game.pouch]:
			for k: String in src:
				rows.append({"text": Db.item_name(k), "right": "×%d" % src[k], "color": Db.METALS[k].color.lerp(Color.WHITE, 0.3) if Db.METALS.has(k) else UiTheme.INK, "desc": "Sac" if src == Game.bag else ("Coffre de la forge" if src == Game.stock else "Provisions")})
		if rows.is_empty():
			rows.append({"text": "Rien. Le vide. Des miettes.", "off": true})
	elif t == 1:
		for id: String in Db.MOBS:
			var n: int = Game.bestiary.get(id, 0)
			var d: Dictionary = Db.MOBS[id]
			rows.append({"text": d.name if n else "???", "right": "%d vaincu%s" % [n, "s" if n > 1 else ""] if n else "", "off": n == 0, "desc": d.note if n else "Pas encore rencontré."})
	else:
		for c: Dictionary in Db.COOKING:
			var need := []
			for k: String in c.needs:
				need.append("%d %s" % [c.needs[k], Db.item_name(k).to_lower()])
			rows.append({"text": Db.ITEMS[c.out].name, "right": " + ".join(need), "desc": Db.ITEMS[c.out].blurb})
	return {"title": "Carnet de Raty", "rows": rows}


static func _pause(_t: int, a: Dictionary) -> Dictionary:
	var rows := [
		{"text": "Reprendre", "act": func() -> String: return "close"},
		{"text": "Réglages", "act": func() -> void: Events.open_menu.emit("reglages", {})},
	]
	if a.get("cave", false):
		rows.append({"text": "Abandonner la descente", "desc": "Tu remontes en laissant la moitié du sac derrière toi.", "act": func() -> String:
			Events.request_scene.emit("forge", {"alive": false})
			return "close"})
	rows.append({"text": "Quitter le jeu", "desc": "La partie est sauvegardée à la forge.", "act": func() -> void:
		if not a.get("cave", false):
			Game.save_game()
		(Engine.get_main_loop() as SceneTree).quit()})
	return {"title": "Pause", "rows": rows, "money": false}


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
	return {"title": "Réglages", "money": false, "rows": [
		{"text": "Qualité graphique", "right": Settings.QUALITY_NAMES[Settings.quality], "desc": "Patate coupe le brouillard volumétrique. Haut vise 60 images/s sur une carte milieu de gamme.", "adjust": func(d: int) -> void:
			Settings.quality = clampi(Settings.quality + d, 0, 3)
			Settings.apply()
			Settings.save()},
		{"text": "Sensibilité souris", "right": pct.call(Settings.mouse_sens), "adjust": num.call("mouse_sens", 0.1, 0.2, 3.0)},
		{"text": "Sensibilité manette", "right": pct.call(Settings.stick_sens), "adjust": num.call("stick_sens", 0.1, 0.3, 3.0)},
		{"text": "Aide à la visée (manette)", "right": oui.call(Settings.aim_assist), "adjust": flip.call("aim_assist")},
		{"text": "Inverser l'axe vertical", "right": oui.call(Settings.invert_y), "adjust": flip.call("invert_y")},
		{"text": "Vibrations", "right": oui.call(Settings.rumble), "adjust": flip.call("rumble")},
		{"text": "Champ de vision", "right": "%d°" % Settings.fov, "adjust": num.call("fov", 5.0, 65.0, 110.0)},
		{"text": "Secousses d'écran", "right": pct.call(Settings.shake), "desc": "À zéro si ça te donne la nausée.", "adjust": num.call("shake", 0.25, 0.0, 1.5)},
		{"text": "Volume", "right": pct.call(Settings.volume), "adjust": num.call("volume", 0.1, 0.0, 1.0)},
		{"text": "Plein écran", "right": oui.call(Settings.fullscreen), "adjust": flip.call("fullscreen")},
		{"text": "Synchro verticale", "right": oui.call(Settings.vsync), "adjust": flip.call("vsync")},
	]}


static func _title(_t: int, a: Dictionary) -> Dictionary:
	var rows := []
	if Game.has_save():
		rows.append({"text": "Continuer", "right": "Jour %d" % Game.day, "act": func() -> String:
			a.start.call()
			return "close"})
	rows.append({"text": "Nouvelle partie", "desc": "Efface la sauvegarde existante." if Game.has_save() else "", "act": func() -> String:
		Game.reset()
		a.start.call()
		return "close"})
	rows.append({"text": "Réglages", "act": func() -> void: Events.open_menu.emit("reglages", {})})
	rows.append({"text": "Quitter", "act": func() -> void: (Engine.get_main_loop() as SceneTree).quit()})
	return {"title": "Dungeon Raty", "subtitle": "Un gobelin forgeron, une cave, et beaucoup trop de grotte en dessous.", "rows": rows, "money": false}
