extends Node
## Toutes les données d'équilibrage. Aucun autre script ne doit contenir de chiffres de contenu.

## Métaux, par rareté croissante. `value` = valeur d'une unité de minerai.
const METALS := {
	"bronze": {"name": "Bronze", "tier": 1, "value": 9, "hp": 3, "color": Color(0.80, 0.45, 0.20), "melt": 0.50},
	"fer": {"name": "Fer", "tier": 2, "value": 22, "hp": 4, "color": Color(0.62, 0.66, 0.72), "melt": 0.60},
	"argent": {"name": "Argent", "tier": 3, "value": 52, "hp": 5, "color": Color(0.86, 0.92, 1.0), "melt": 0.55},
	"mithril": {"name": "Mithril", "tier": 4, "value": 120, "hp": 6, "color": Color(0.35, 0.85, 0.95), "melt": 0.72},
	"orichalque": {"name": "Orichalque", "tier": 5, "value": 280, "hp": 8, "color": Color(1.0, 0.42, 0.12), "melt": 0.82},
}
const METAL_ORDER := ["bronze", "fer", "argent", "mithril", "orichalque"]

## Ce qui se forge. `ore` = unités de minerai, `mult` = valeur ajoutée, `hits` = coups de marteau.
const RECIPES := {
	"marmite": {"name": "Marmite", "ore": 2, "mult": 1.7, "hits": 4, "tier": 1, "blurb": "Toute expédition commence par un ragoût."},
	"dague": {"name": "Dague", "ore": 2, "mult": 1.8, "hits": 4, "tier": 1, "blurb": "Petite, pointue, pratique."},
	"epee": {"name": "Épée", "ore": 3, "mult": 2.0, "hits": 6, "tier": 1, "blurb": "Le classique des aventuriers pressés de mourir."},
	"hache": {"name": "Hache", "ore": 4, "mult": 2.05, "hits": 6, "tier": 1, "blurb": "Pour les gens qui ne visent pas."},
	"bouclier": {"name": "Bouclier", "ore": 5, "mult": 2.15, "hits": 7, "tier": 2, "blurb": "Sert aussi de plat à gratin."},
	"casque": {"name": "Casque", "ore": 4, "mult": 2.2, "hits": 7, "tier": 2, "blurb": "Taille unique. Unique gobelin."},
}
const QUALITIES := [
	{"name": "Tordu", "mult": 0.55, "color": Color(0.62, 0.55, 0.50)},
	{"name": "Correct", "mult": 1.0, "color": Color(0.90, 0.88, 0.80)},
	{"name": "Beau", "mult": 1.3, "color": Color(0.55, 0.85, 0.45)},
	{"name": "Superbe", "mult": 1.7, "color": Color(0.45, 0.72, 1.0)},
	{"name": "Chef-d'œuvre", "mult": 2.4, "color": Color(1.0, 0.76, 0.25)},
]

## Provisions, butin et plats. heal/stamina à l'usage ; `buff` = [nom, secondes].
const ITEMS := {
	"ration": {"name": "Ration", "price": 12, "heal": 25, "blurb": "Pain dur, fromage plus dur.", "shop": true, "use": "eat"},
	"potion": {"name": "Potion douteuse", "price": 45, "heal": 70, "blurb": "Rouge. Tiède. Efficace.", "shop": true, "use": "eat"},
	"fagot": {"name": "Fagot de camp", "price": 18, "blurb": "Allume un feu de camp pour cuisiner et te reposer.", "shop": true, "use": ""},
	"corde": {"name": "Corde de rappel", "price": 35, "blurb": "Remonte à la forge avec tout ton butin.", "shop": true, "use": "recall"},
	"bombe": {"name": "Pétard gobelin", "price": 28, "blurb": "Creuse. Beaucoup. Recule.", "shop": true, "use": "bomb"},
	"viande_rat": {"name": "Cuisse de rat", "price": 4, "food": "viande", "blurb": "Maigre mais honnête."},
	"aile_chauve": {"name": "Aile de chauve-souris", "price": 5, "food": "viande", "blurb": "Croustille si on la grille."},
	"gelee": {"name": "Gelée de slime", "price": 6, "food": "liant", "blurb": "Rincer trois fois. Sécher. Prier."},
	"champignon": {"name": "Cèpe luisant", "price": 4, "food": "legume", "blurb": "Il brille. C'est normal, paraît-il."},
	"os": {"name": "Os à moelle", "price": 7, "food": "os", "blurb": "Le propriétaire n'en avait plus l'usage."},
	"chair_zombie": {"name": "Barbaque faisandée", "price": 2, "food": "louche", "blurb": "Affinée quarante ans en cave."},
	"brochette": {"name": "Brochettes de rat", "price": 14, "heal": 45, "blurb": "Un classique des tunnels.", "use": "eat"},
	"poelee": {"name": "Poêlée luisante", "price": 16, "heal": 30, "buff": ["lueur", 120.0], "blurb": "Tu éclaires de l'intérieur.", "use": "eat"},
	"aspic": {"name": "Aspic de slime", "price": 20, "heal": 35, "buff": ["rebond", 90.0], "blurb": "Tremblotant. Ça rend élastique.", "use": "eat"},
	"bouillon": {"name": "Bouillon d'os", "price": 26, "heal": 60, "buff": ["costaud", 120.0], "blurb": "Il a mijoté plus longtemps qu'il n'a vécu.", "use": "eat"},
	"ragout": {"name": "Ragoût du mineur", "price": 34, "heal": 100, "buff": ["vigueur", 150.0], "blurb": "Tout ce qui traînait, mais avec amour.", "use": "eat"},
	"infame": {"name": "Tambouille infâme", "price": 1, "heal": 12, "blurb": "Techniquement comestible.", "use": "eat"},
}
const QUICK := ["ration", "potion", "brochette", "poelee", "aspic", "bouillon", "ragout", "infame", "bombe", "corde"]
## Cuisine au camp : ingrédients nécessaires -> plat. Première recette qui correspond.
const COOKING := [
	{"needs": {"viande_rat": 1, "champignon": 1, "os": 1}, "out": "ragout"},
	{"needs": {"os": 2}, "out": "bouillon"},
	{"needs": {"gelee": 1, "champignon": 1}, "out": "aspic"},
	{"needs": {"viande_rat": 2}, "out": "brochette"},
	{"needs": {"aile_chauve": 1, "champignon": 1}, "out": "poelee"},
	{"needs": {"champignon": 2}, "out": "poelee"},
	{"needs": {"chair_zombie": 1}, "out": "infame"},
]
const BUFFS := {
	"lueur": "Lueur : tu vois plus loin",
	"rebond": "Rebond : double saut",
	"costaud": "Costaud : −35 % de dégâts",
	"vigueur": "Vigueur : endurance ×2",
}

## Bestiaire. `scene` optionnel : un script dédié dans src/mobs, sinon comportement `ai`.
const MOBS := {
	"rat": {"name": "Rat de cave", "ai": "ground", "hp": 14, "dmg": 7, "speed": 4.4, "reach": 1.1, "windup": 0.38, "radius": 0.30, "height": 0.5, "drop": {"viande_rat": 0.8}, "coins": 1, "note": "Toujours en bande. Cuisse à griller, queue à jeter."},
	"chauve_souris": {"name": "Chauve-souris", "ai": "flyer", "hp": 9, "dmg": 6, "speed": 5.2, "reach": 0.9, "windup": 0.30, "radius": 0.28, "height": 0.4, "drop": {"aile_chauve": 0.7}, "coins": 1, "note": "Fuit la lumière vive, sauf si elle a faim."},
	"slime": {"name": "Slime", "ai": "hopper", "hp": 26, "dmg": 9, "speed": 3.4, "reach": 1.0, "windup": 0.45, "radius": 0.40, "height": 0.7, "drop": {"gelee": 1.0}, "coins": 2, "note": "Un estomac qui a oublié d'avoir un corps autour."},
	"squelette": {"name": "Squelette", "ai": "ground", "hp": 38, "dmg": 15, "speed": 3.3, "reach": 1.7, "windup": 0.55, "radius": 0.32, "height": 1.6, "drop": {"os": 0.9}, "coins": 5, "note": "Pare-le : il se démonte. Bouillon conseillé."},
	"zombie": {"name": "Zombie mineur", "ai": "ground", "hp": 70, "dmg": 20, "speed": 1.9, "reach": 1.5, "windup": 0.75, "radius": 0.38, "height": 1.6, "drop": {"chair_zombie": 0.9}, "coins": 6, "note": "Creuse encore, par habitude. Ne pas manger. Sauf si."},
}

## Strates, de haut en bas.
const STRATA := [
	{"name": "Les Galeries humides", "sub": "Ça sent la cave. C'est la tienne.", "ores": {"bronze": 1.0, "fer": 0.12}, "mobs": {"rat": 1.0, "chauve_souris": 0.7}, "rooms": 9, "count": 13, "rock": "humide", "fog": Color(0.62, 0.62, 0.55), "ambient": Color(0.40, 0.37, 0.45), "glow": Color(0.72, 0.86, 0.66)},
	{"name": "La Champignonnière", "sub": "Tout ici pousse, même ce qui ne devrait pas.", "ores": {"bronze": 0.5, "fer": 1.0}, "mobs": {"slime": 1.0, "rat": 0.7, "chauve_souris": 0.5}, "rooms": 11, "count": 17, "rock": "mousse", "fog": Color(0.62, 0.66, 0.46), "ambient": Color(0.43, 0.44, 0.40), "glow": Color(0.90, 0.88, 0.48)},
	{"name": "L'Ossuaire", "sub": "Des mineurs. Beaucoup de mineurs.", "ores": {"fer": 0.6, "argent": 1.0}, "mobs": {"squelette": 1.0, "zombie": 0.35, "chauve_souris": 0.4}, "rooms": 12, "count": 19, "rock": "os", "fog": Color(0.72, 0.62, 0.48), "ambient": Color(0.43, 0.37, 0.38), "glow": Color(0.98, 0.82, 0.52)},
	{"name": "Le Lac de cristal", "sub": "Même la lumière a froid.", "ores": {"argent": 0.6, "mithril": 1.0}, "mobs": {"squelette": 0.8, "slime": 0.8, "zombie": 0.6}, "rooms": 13, "count": 22, "rock": "cristal", "fog": Color(0.60, 0.66, 0.78), "ambient": Color(0.36, 0.38, 0.50), "glow": Color(0.66, 0.82, 0.96)},
	{"name": "La Gueule de braise", "sub": "Quelque chose respire en dessous.", "ores": {"mithril": 0.6, "orichalque": 1.0}, "mobs": {"zombie": 1.0, "squelette": 1.0}, "rooms": 14, "count": 26, "rock": "braise", "fog": Color(0.74, 0.44, 0.32), "ambient": Color(0.44, 0.27, 0.29), "glow": Color(1.0, 0.52, 0.22)},
]
## Multiplicateur PV/dégâts des monstres par strate.
const DEPTH_HP := [1.0, 1.3, 1.6, 2.2, 3.0]
const DEPTH_DMG := [1.0, 1.2, 1.4, 1.8, 2.3]

## Améliorations : un niveau = un coût {or, minerai}. `values` indexé par niveau (0 = départ).
const UPGRADES := {
	"pioche": {"name": "Pioche", "blurb": "Mine des métaux plus durs, plus vite.", "values": [1, 2, 3, 4, 5], "costs": [{"or": 90, "bronze": 6}, {"or": 320, "fer": 8}, {"or": 950, "argent": 8}, {"or": 2600, "mithril": 8}]},
	"arme": {"name": "Arme", "blurb": "Des dégâts, tout simplement.", "values": [9, 15, 24, 38, 60], "costs": [{"or": 80, "bronze": 5}, {"or": 300, "fer": 7}, {"or": 900, "argent": 7}, {"or": 2400, "mithril": 7}]},
	"armure": {"name": "Tablier de cuir", "blurb": "+ points de vie maximum.", "values": [100, 125, 155, 190, 240], "costs": [{"or": 70}, {"or": 260, "fer": 4}, {"or": 800, "argent": 5}, {"or": 2200, "mithril": 5}]},
	"sac": {"name": "Sac à dos", "blurb": "+ place pour le minerai.", "values": [14, 22, 32, 45, 60], "costs": [{"or": 60}, {"or": 200}, {"or": 600}, {"or": 1600}]},
	"lanterne": {"name": "Lanterne", "blurb": "Éclaire plus loin dans le noir.", "values": [9.0, 11.5, 14.0, 17.0], "costs": [{"or": 50}, {"or": 220}, {"or": 700}]},
	"bottes": {"name": "Bottes", "blurb": "+ endurance pour courir et esquiver.", "values": [100, 130, 165, 210], "costs": [{"or": 65}, {"or": 240}, {"or": 750}]},
}

const CUSTOMERS := ["Aventurière pressée", "Nain nostalgique", "Mage myope", "Chevalier fauché", "Cuisinier de donjon", "Elfe difficile", "Orc poli", "Collectionneuse"]


func item_name(id: String) -> String:
	return METALS[id].name if METALS.has(id) else ITEMS[id].name


## Prix juste d'un objet forgé {recipe, metal, quality}.
func fair_price(it: Dictionary) -> int:
	var r: Dictionary = RECIPES[it.recipe]
	return roundi(r.ore * METALS[it.metal].value * r.mult * QUALITIES[it.quality].mult)


func craft_name(it: Dictionary) -> String:
	return "%s %s %s" % [RECIPES[it.recipe].name, "d'" + METALS[it.metal].name.to_lower() if METALS[it.metal].name[0] in "AO" else "de " + METALS[it.metal].name.to_lower(), "(%s)" % QUALITIES[it.quality].name.to_lower()]
